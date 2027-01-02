class_name HeroKeeper
extends Node
## Guarda o herói sozinho e o põe de volta quando o jogo reabre: onde estava e para onde olhava, a
## hora do dia, nível, XP, pontos e atributos, as barras, as moedas (e as que ficaram onde ele
## caiu), a bolsa, o que veste, onde acorda se cair e os baús já esvaziados. O que ele tem vai ao
## disco assim que muda; o lugar, a hora e as barras, a cada PLACE_SECONDS e ao sair
## (GameExit.closing). As missões, os chefes e o mapa têm os seus (QuestLedger, BossLedger,
## ExploredMap). Só o jogo de verdade cria um (Hub.keeps_progress). Números do Claude.

const GROUP: StringName = &"hero_keeper"
const LOOK_SECONDS: float = 0.5
const PLACE_SECONDS: float = 5.0
const NO_TASK: int = -1

## Só o que muda andando, por fora do que ele tem.
const PASSING: Array[String] = ["place", "looks", "time", "bars"]

## Corpo escolhido (CharacterSelect.Choice, pelo nome).
var body: String = ""

var _player: PlayerController
var _combat: PlayerCombat
var _bag: Inventory
var _day_night: DayNightCycle
var _camera_yaw: Node3D
## Baú (DungeonChest.key) -> o que já saiu dele.
var _chests: Dictionary = {}
## O último lugar calmo: no meio da luta não se guarda, para não voltar em cima do bicho.
var _place: Vector3
var _written: Dictionary[String, Dictionary] = {}
var _bag_snapshot: Dictionary = {}
var _bag_dirty: bool = true
var _chests_snapshot: Dictionary = {}
var _chests_dirty: bool = true
var _seconds: float = 0.13
var _seconds_since_place: float = 0.0
var _is_open: bool = false
var _writing: int = NO_TASK


func _init(player: PlayerController, day_night: DayNightCycle) -> void:
	name = "HeroKeeper"
	# Missão e loja pausam o jogo, e é nelas que as moedas mudam.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = player
	_combat = player.get_node(^"PlayerCombat")
	_bag = player.get_node(^"Inventory")
	_day_night = day_night
	_camera_yaw = player.get_node(^"CameraYaw")
	add_to_group(GROUP)


func _ready() -> void:
	GameExit.closing.connect(keep.bind(true))
	_bag.changed.connect(_mark_bag_dirty)
	_bag.equipment_changed.connect(_mark_bag_dirty)
	_bag.coins_changed.connect(_mark_bag_dirty.unbind(1))


func _exit_tree() -> void:
	keep(true)


func _process(delta: float) -> void:
	_seconds += delta
	_seconds_since_place += delta

	if _is_open and _seconds >= LOOK_SECONDS:
		_seconds = 0.0
		keep()


## Põe de volta o herói guardado e passa a guardar. Devolve onde ele estava (Vector3.INF se não há
## herói guardado: o jogo começa do começo).
func open(sections: Dictionary[String, Dictionary]) -> Vector3:
	var hero: Dictionary = sections.get(HeroLedger.HERO, {})
	var here: Vector3 = Vector3.INF

	if sections.is_empty():
		# O jogo de antes guardava só os chefes: o que eles deram volta para a bolsa.
		BossLedger.give_back(_bag)
	else:
		_chests = sections.get(HeroLedger.CHESTS, {})
		# As duas joias agora estão na cripta. Não repetir a já retirada da galeria.
		var old: Variant = _chests.get("sealed_keep_gallery")
		if old is Array and "anel_vigia" in old:
			var taken: Array = HeroLedger.pick(_chests, "sealed_keep_crypt", []).duplicate()
			if "anel_vigia" not in taken:
				taken.append("anel_vigia")
			_chests["sealed_keep_crypt"] = taken
		_chests_dirty = true
		_combat.keep_fallen = HeroLedger.pick(hero, "keep_fallen", {}).duplicate()
		_restore_strength(hero)
		KeptBag.bring_back(_bag, sections.get(HeroLedger.BAG, {}))
		BossLedger.give_key_back(_bag)
		_restore_bars(HeroLedger.pick(hero, "bars", {}))
		_restore_fall(hero, sections.get(HeroLedger.STAIN, {}))
		_restore_time(HeroLedger.pick(hero, "time", -1.0))
		here = HeroLedger.pick(hero, "place", Vector3.INF)

	_place = here if here.is_finite() else _player.global_position

	if hero.has("looks"):
		_camera_yaw.rotation.y = HeroLedger.pick(hero, "looks", 0.0)
		# O corpo de costas para a câmera.
		(_player.get_node(^"CharacterModel") as Node3D).rotation.y = _camera_yaw.rotation.y + PI

	# Mais tarde no quadro: os baús que acabaram de entrar ainda estão indo para o lugar deles.
	get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, DungeonChest.GROUP, &"ask_keeper")
	_is_open = true

	return here


## Escreve o que há de novo, numa thread. Com wait, só volta com o arquivo pronto (o jogo fechando).
func keep(wait: bool = false) -> void:
	if _writing != NO_TASK and (wait or WorkerThreadPool.is_task_completed(_writing)):
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = NO_TASK

	if not _is_open or _writing != NO_TASK:
		return

	var now: Dictionary[String, Dictionary] = _sections()

	if not (wait or _is_place_due()) and _same_belongings(now, _written):
		return

	if now == _written:
		return

	_written = now
	_seconds_since_place = 0.0

	var write: Callable = HeroLedger.write.bind(HeroLedger.text_of(now), HeroLedger.file_path())

	if wait:
		write.call()
	else:
		_writing = WorkerThreadPool.add_task(write, false, "Hero")


## O que já saiu deste baú (DungeonChest pergunta ao entrar na cena).
func tell_chest(chest: DungeonChest) -> void:
	if _chests.get(chest.key) is Array:
		chest.recall(_chests[chest.key])


## O baú deu algo, ou voltou a ficar cheio ("Restaurar mundo").
func note_chest(chest: DungeonChest) -> void:
	var taken: Array = chest.taken()

	if taken.is_empty():
		_chests.erase(chest.key)
	else:
		_chests[chest.key] = taken

	_chests_dirty = true


func _is_place_due() -> bool:
	return _seconds_since_place >= PLACE_SECONDS


func _mark_bag_dirty() -> void:
	_bag_dirty = true


static func _same_belongings(
	now: Dictionary[String, Dictionary], written: Dictionary[String, Dictionary]
) -> bool:
	if written.is_empty():
		return false

	if (
		now[HeroLedger.BAG] != written[HeroLedger.BAG]
		or now[HeroLedger.STAIN] != written[HeroLedger.STAIN]
		or now[HeroLedger.CHESTS] != written[HeroLedger.CHESTS]
	):
		return false

	var now_hero: Dictionary = now[HeroLedger.HERO]
	var written_hero: Dictionary = written[HeroLedger.HERO]

	for key in now_hero:
		if not PASSING.has(key) and now_hero[key] != written_hero.get(key):
			return false

	return true


func _sections() -> Dictionary[String, Dictionary]:
	var is_down: bool = PlayerCombat.is_fallen(_player)
	var vitals: Vitals = _combat.vitals
	var attributes: Dictionary = {}
	var bars: Dictionary = {}
	var stain: Dictionary = {}

	if is_down:
		_place = _combat.waking_place().origin
	elif _combat.waking_place() != _combat.home:
		# Os salões só são montados depois de cruzar a porta.
		_place = _combat.waking_place().origin
	elif not _combat.is_fighting():
		_place = _player.global_position

	for stat: String in HeroAttributes.Stat:
		attributes[stat] = _combat.attributes.base_level(HeroAttributes.Stat[stat])

	for pool: String in Vitals.Pool:
		var of: Vitals.Pool = Vitals.Pool[pool]

		bars[pool] = snappedf(vitals.maximum(of) if is_down else vitals.value(of), 0.1)

	if _combat.dropped_coins() > 0:
		# Com a cena fechando ela já saiu da árvore: vale o lugar na cena, que está na origem.
		stain = {"coins": _combat.dropped_coins(), "place": _combat.stain.position}

	if _bag_dirty:
		_bag_snapshot = KeptBag.of(_bag)
		_bag_dirty = false

	if _chests_dirty:
		_chests_snapshot = _chests.duplicate(true)
		_chests_dirty = false

	return {
		HeroLedger.HERO:
		{
			"body": body,
			"place": _place.snappedf(0.01),
			"looks": snappedf(_camera_yaw.rotation.y, 0.01),
			"time": snappedf(_day_night.time_of_day(), 0.001),
			"home": _combat.home.origin.snappedf(0.01),
			"level": _combat.level,
			"xp": _combat.xp,
			"points": _combat.unspent_points,
			"attributes": attributes,
			"bars": bars,
			"keep_fallen": _combat.keep_fallen.duplicate(),
		},
		HeroLedger.BAG: _bag_snapshot,
		HeroLedger.STAIN: stain,
		HeroLedger.CHESTS: _chests_snapshot,
	}


func _restore_strength(hero: Dictionary) -> void:
	var attributes: Dictionary = HeroLedger.pick(hero, "attributes", {})

	_combat.set_level(HeroLedger.pick(hero, "level", 1))
	var last_xp: float = maxf(0.0, _combat.xp_needed() - 1.0)
	_combat.xp = clampf(HeroLedger.pick(hero, "xp", 0.0), 0.0, last_xp)

	for stat: String in attributes:
		if HeroAttributes.Stat.has(stat) and attributes[stat] is int:
			_combat.attributes.set_level(
				HeroAttributes.Stat[stat], attributes[stat], _combat.vitals
			)

	# Before the cap, XP could award more levels and points than the hero could use.
	_combat.unspent_points = clampi(
		HeroLedger.pick(hero, "points", 0), 0, _combat.attributes.points_left_to_max()
	)
	_combat.points_changed.emit()


func _restore_bars(bars: Dictionary) -> void:
	for pool: String in bars:
		if Vitals.Pool.has(pool) and bars[pool] is float:
			_combat.vitals.recall(Vitals.Pool[pool], bars[pool])


func _restore_fall(hero: Dictionary, stain: Dictionary) -> void:
	var home: Vector3 = HeroLedger.pick(hero, "home", Vector3.INF)
	var coins: int = HeroLedger.pick(stain, "coins", 0)
	var at: Vector3 = HeroLedger.pick(stain, "place", Vector3.INF)

	if home.is_finite():
		_combat.home.origin = home

	if coins > 0 and at.is_finite():
		_combat.stain = CoinStain.lay(_player, coins, at)


## Só para a frente: o calendário das estradas conta os dias a partir do relógio.
func _restore_time(time: float) -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(DayNightCycle.TIME_ARGUMENT):
			return

	if time < 0.0:
		return

	_day_night.game_seconds = (
		fposmod(time - _day_night.start_time_of_day, 1.0) * _day_night.cycle_seconds()
	)
