class_name BossFight
extends Node3D
## A luta de um chefe numa arena, no encaixe combinado com as masmorras (Dungeon dá boss_id, centro
## e raio): setup(boss_id, center, radius, prey) e os sinais started, won e reset. O chefe espera
## no meio; quando o herói entra, a névoa fecha o círculo, a barra com o nome sobe e a música dele
## entra. O herói caiu (ou saiu do lugar por teleporte): tudo volta ao começo e a luta recomeça
## inteira. Vencido, o chefe é anotado (BossLedger), não volta mais e paga o prêmio uma vez só, com
## a lista do que deu na barra. Herói que se cura no meio da luta é punido (Boss.punish).
## "Restaurar mundo" (restore) tira o chefe da lista dos vencidos e o põe de pé de novo: vencido
## outra vez, paga outra vez (dono, 21/12).

signal started
signal won
signal reset

enum Stage { EMPTY, WAITING, FIGHTING, LOST, OVER }

## A luta começa com o herói bem dentro do círculo, para a névoa não fechar em cima dele.
const START_SHARE: float = 0.82
const START_HEIGHT: float = 4.0
## Até onde o herói vai: o corpo dele não entra na névoa.
const EDGE: float = 0.7
## Longe assim do círculo o herói não andou, foi levado (teleporte): a luta recomeça.
const TAKEN_AWAY: float = 4.0
## Mais alto que isto sobre a arena o herói saiu dela.
const CEILING: float = 9.0
## Vida a mais num quadro que já é cura (poção, comida): a volta sozinha da vida dá 2 por segundo,
## e a poção da roda, 120 em 0,7 s. Número do Claude.
const HEAL_JUMP: float = 0.5
const MUSIC: AudioStream = preload("res://art/audio/music/temas/sword_of_the_sky_empire.ogg")

var boss_id: StringName
var arena_radius: float = 0.0
var prey: Node3D
var boss: Boss
## (x, z) -> altura do chão da arena; sem ele, plano na altura do centro.
var ground: Callable

var _stage: Stage = Stage.EMPTY
var _bar: BossBar = BossBar.new()
var _fog: BossFog
var _usual_music: AudioStream
var _guards: BossGuards = BossGuards.new()
## A vida do herói no quadro anterior da luta: subiu, ele se curou.
var _hero_health: float = INF
var _act_by_stage: Dictionary[Stage, Callable] = {
	Stage.WAITING: _await_hero,
	Stage.FIGHTING: _referee,
	Stage.LOST: _start_over,
}


func _ready() -> void:
	add_child(_bar)
	add_child(_guards)
	add_to_group(Destruction.RESTORABLE_GROUP)


func _exit_tree() -> void:
	_give_music_back()


## Põe o chefe esperando no meio da arena; se ele já foi vencido, não põe ninguém.
func setup(id: StringName, center: Vector3, radius: float, hero: Node3D) -> void:
	boss_id = id
	arena_radius = radius
	prey = hero
	global_position = center

	if BossLedger.is_defeated(id):
		_stage = Stage.OVER

		return

	_place_boss()


## "Restaurar mundo": o chefe, vencido ou no meio da luta, volta inteiro a esperar no meio.
func restore() -> void:
	if _stage == Stage.EMPTY:
		return

	BossLedger.forget(boss_id)

	if _fog != null:
		_close_arena()

	if is_instance_valid(boss):
		boss.queue_free()

	_place_boss()
	_hero_health = INF


func is_fighting() -> bool:
	return _stage == Stage.FIGHTING


func _physics_process(_delta: float) -> void:
	if prey == null or not _act_by_stage.has(_stage):
		return

	_act_by_stage[_stage].call(prey.global_position - global_position)


func _await_hero(offset: Vector3) -> void:
	var is_inside: bool = Vector2(offset.x, offset.z).length() <= arena_radius * START_SHARE

	if not is_inside or absf(offset.y) > START_HEIGHT or PlayerCombat.is_fallen(prey):
		return

	_stage = Stage.FIGHTING
	_fog.close_in()
	_bar.open(BossCatalog.of(boss_id)["name"], _notch())
	_take_music()
	boss.rouse()
	_guards.call_in(boss_id, 1, arena_radius, prey, boss.ground)
	started.emit()


## Durante a luta: a barra segue a vida, o herói não passa da névoa, e a queda dele acaba a luta.
func _referee(offset: Vector3) -> void:
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var outside: float = flat.length() - (arena_radius - EDGE)

	_bar.show_share(boss.vitals.share(Vitals.Pool.HEALTH))
	_watch_healing()

	# Voando acima da névoa (montaria, modo GM) também sai da luta.
	if PlayerCombat.is_fallen(prey) or outside > TAKEN_AWAY or offset.y > CEILING:
		_stage = Stage.LOST
		boss.stand_down()
		_close_arena()

		return

	if outside > 0.0:
		prey.global_position -= flat.normalized() * outside


## O herói acordou noutro lugar: o chefe volta inteiro ao meio.
func _start_over(_offset: Vector3) -> void:
	if PlayerCombat.is_fallen(prey):
		return

	boss.queue_free()
	_place_boss()
	_hero_health = INF
	reset.emit()


func _place_boss() -> void:
	if _fog == null:
		_fog = BossFog.new(arena_radius)
		add_child(_fog)

	boss = Boss.new(boss_id)
	boss.prey = prey
	boss.arena_center = global_position
	boss.arena_radius = arena_radius
	boss.ground = ground if ground.is_valid() else _flat_ground
	boss.died.connect(_on_boss_died)
	boss.phase_changed.connect(_on_phase_changed)
	add_child(boss)
	_stage = Stage.WAITING


func _flat_ground(_x: float, _z: float) -> float:
	return global_position.y


func _notch() -> float:
	return BossCatalog.second_phase_of(boss_id) if BossCatalog.of(boss_id)["phases"] > 1 else 0.0


## A vida do herói subiu (poção, comida) no meio da luta: o chefe pune.
func _watch_healing() -> void:
	var hero_vitals: Vitals = prey.get_node_or_null(^"Vitals") as Vitals
	var health: float = hero_vitals.value(Vitals.Pool.HEALTH) if hero_vitals != null else 0.0

	if health > _hero_health + HEAL_JUMP:
		boss.punish()

	_hero_health = health


func _on_boss_died(_boss: Creature) -> void:
	var inventory: Inventory = get_tree().get_first_node_in_group(Inventory.GROUP) as Inventory
	# Sem bolsa ele não fica anotado: a vitória não gasta o prêmio sem pagar.
	var is_first_time: bool = inventory != null and BossLedger.record(boss_id)
	var prizes: Array[StringName] = []

	if is_first_time:
		prizes = BossCatalog.rewards_of(boss_id)

	_stage = Stage.OVER
	_bar.show_share(0.0)
	_close_arena()
	_bar.announce_defeat(prizes)

	if inventory == null:
		push_error("No hero bag to pay the prize of %s" % boss_id)

	if is_first_time:
		BossLedger.pay(boss_id, inventory)
		_show_rewards(inventory)

	won.emit()


## O aviso de coleta na tela, um por prêmio.
func _show_rewards(inventory: Inventory) -> void:
	for item in BossCatalog.rewards_of(boss_id):
		inventory.item_picked_up.emit(item, 1)


func _on_phase_changed(phase: int) -> void:
	_guards.call_in(boss_id, phase, arena_radius, prey, boss.ground)


func _close_arena() -> void:
	_guards.dismiss()
	_fog.lift()
	_bar.close()
	_give_music_back()


## A música do chefe no lugar da de combate, pelo tempo da luta.
func _take_music() -> void:
	var soundscape: Soundscape = get_tree().get_first_node_in_group(Soundscape.GROUP) as Soundscape

	if soundscape == null:
		return

	_usual_music = soundscape.music_by_mood.get(Soundscape.Mood.BATTLE)
	soundscape.music_by_mood[Soundscape.Mood.BATTLE] = MUSIC
	# Já em combate (um guarda na porta), a paisagem só troca a música se o clima mudar.
	soundscape.mood = Soundscape.Mood.WILDS


func _give_music_back() -> void:
	var soundscape: Soundscape

	if _usual_music == null:
		return

	soundscape = get_tree().get_first_node_in_group(Soundscape.GROUP) as Soundscape

	if soundscape != null:
		soundscape.music_by_mood[Soundscape.Mood.BATTLE] = _usual_music

	_usual_music = null
