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
## O chefe acabou de ser posto à espera (de novo, a cada recomeço): quem tem lugar para ele o leva.
signal placed(boss: Boss)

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
## Segundos mínimos entre duas punições de cura (dois goles seguidos não são duas punições).
## Número do Claude.
const PUNISH_GAP: float = 4.0
## A notícia do catálogo (news) depois do prêmio na tela.
const NEWS_AFTER: float = 4.5
## Esperando, o chefe dorme com o herói além disto (m) e acorda com ele aquém: os oito do andar, na
## pose de espera a quilômetros dali, custavam 2 dos 10 ms de cada quadro na vila.
const SLEEPS: Vector2 = Vector2(130.0, 120.0)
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
var _hazards: BossHazards = BossHazards.new()
## Segundos desde a última punição de cura.
var _since_punish: float = INF
var _act_by_stage: Dictionary[Stage, Callable] = {
	Stage.WAITING: _await_hero,
	Stage.FIGHTING: _referee,
	Stage.LOST: _start_over,
}


func _ready() -> void:
	add_child(_bar)
	add_child(_guards)
	add_child(_hazards)
	add_to_group(Destruction.RESTORABLE_GROUP)


func _exit_tree() -> void:
	_give_music_back()


## Põe o chefe esperando no meio da arena; se ele já foi vencido, não põe ninguém.
func setup(id: StringName, center: Vector3, radius: float, hero: Node3D) -> void:
	boss_id = id
	arena_radius = radius
	prey = hero
	global_position = center
	_listen_to_the_bag()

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
	_since_punish = INF


func is_fighting() -> bool:
	return _stage == Stage.FIGHTING


func _physics_process(delta: float) -> void:
	_since_punish += delta

	if prey == null or not _act_by_stage.has(_stage):
		return

	_act_by_stage[_stage].call(prey.global_position - global_position)


func _await_hero(offset: Vector3) -> void:
	var is_inside: bool = Vector2(offset.x, offset.z).length() <= arena_radius * START_SHARE

	_rest_from_afar(offset.length())

	if not is_inside or absf(offset.y) > START_HEIGHT or PlayerCombat.is_fallen(prey):
		return

	_stage = Stage.FIGHTING
	_fog.close_in()
	_bar.open(BossCatalog.of(boss_id)["name"], _notch(), BossCatalog.has_stacked_bar(boss_id))
	_take_music()
	boss.rouse()
	_guards.call_in(boss_id, 1, arena_radius, prey, boss.ground)
	started.emit()


## Nada do chefe roda enquanto ninguém o vê: nem script, nem animação, nem os pés dele.
func _rest_from_afar(distance: float) -> void:
	var is_asleep: bool = boss.process_mode == PROCESS_MODE_DISABLED

	if distance > SLEEPS.x and not is_asleep:
		_let_run(PROCESS_MODE_DISABLED)
	elif distance < SLEEPS.y and is_asleep:
		_let_run(PROCESS_MODE_INHERIT)


func _let_run(mode: ProcessMode) -> void:
	for part: Node in [boss, _guards, _bar, _hazards]:
		part.process_mode = mode


## Durante a luta: a barra segue a vida, o herói não passa da névoa, e a queda dele acaba a luta.
func _referee(offset: Vector3) -> void:
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var outside: float = flat.length() - (arena_radius - EDGE)

	_bar.show_share(boss.vitals.share(Vitals.Pool.HEALTH))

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
	_since_punish = INF
	reset.emit()


func _place_boss() -> void:
	if _fog == null:
		_fog = BossFog.new(arena_radius)
		add_child(_fog)

	boss = Boss.new(boss_id)
	boss.prey = prey
	boss.rotation.y = BossCatalog.of(boss_id).get("faces", 0.0)
	boss.arena_center = global_position
	boss.arena_radius = arena_radius
	boss.ground = ground if ground.is_valid() else _flat_ground
	boss.died.connect(_on_boss_died)
	boss.phase_changed.connect(_on_phase_changed)
	add_child(boss)
	_hazards.watch(boss)
	_guards.boss = boss
	get_tree().call_group(FallingLoad.GROUP, &"restore")
	_let_run(PROCESS_MODE_INHERIT)
	_stage = Stage.WAITING
	placed.emit(boss)


func _flat_ground(_x: float, _z: float) -> float:
	return global_position.y


func _listen_to_the_bag() -> void:
	var bag: Inventory = prey.get_node_or_null(^"Inventory") as Inventory

	if bag != null and not bag.item_used.is_connected(_on_item_used):
		bag.item_used.connect(_on_item_used)


func _notch() -> float:
	return BossCatalog.share_of_phase(boss_id, 2) if BossCatalog.of(boss_id)["phases"] > 1 else 0.0


## O herói comeu ou bebeu algo que cura no meio da luta: o chefe que sabe punir pune, uma vez por
## gole e não de novo antes de PUNISH_GAP (as adagas da Margit, o salto do Artorias).
func _on_item_used(item: StringName) -> void:
	var heals: bool = ItemCatalog.restores_of(item).has(Vitals.Pool.HEALTH)

	if not heals or _stage != Stage.FIGHTING or _since_punish < PUNISH_GAP:
		return

	if BossCatalog.punishes_heals(boss_id):
		boss.punish()
		_since_punish = 0.0


func _on_boss_died(_boss: Creature) -> void:
	var inventory: Inventory = get_tree().get_first_node_in_group(Inventory.GROUP) as Inventory
	# Sem bolsa ele não fica anotado: a vitória não gasta o prêmio sem pagar.
	var is_first_time: bool = inventory != null and BossLedger.record(boss_id)
	var given: Array[StringName] = []

	_stage = Stage.OVER
	_bar.show_share(0.0)
	_close_arena()

	if inventory == null:
		push_error("No hero bag to pay the prize of %s" % boss_id)

	if is_first_time:
		given = BossLedger.pay(boss_id, inventory)
		_show_rewards(inventory, given)
		given.append_array(_leave_spoils(inventory))

	_bar.announce_defeat(given)

	if BossCatalog.of(boss_id).has("news"):
		get_tree().create_timer(NEWS_AFTER).timeout.connect(
			tell.bind(BossCatalog.of(boss_id)["news"])
		)

	won.emit()


## Uma notícia no lugar do nome dele (a âncora que se soltou).
func tell(news: String) -> void:
	_bar.tell(news)


## O material que ele deixa (spoils): soma ao da bolsa, e não volta como a arma volta.
func _leave_spoils(inventory: Inventory) -> Array:
	var spoils: Dictionary = BossCatalog.of(boss_id).get("spoils", {})

	for item: StringName in spoils:
		inventory.add_item(item, spoils[item])
		inventory.item_picked_up.emit(item, spoils[item])

	return spoils.keys()


## O aviso de coleta na tela, um por prêmio que entrou de fato.
func _show_rewards(inventory: Inventory, given: Array[StringName]) -> void:
	for item in given:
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
