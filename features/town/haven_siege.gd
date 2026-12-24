class_name HavenSiege
extends Node3D
## A noite dos goblins em Glasshaven (docs/review/andar1_completo.md, §9.1, Defesa): uma vez por
## semana do jogo, ao escurecer, o sino toca, o povo arrasta estacas e carros para o portão do sul e
## acende os cestos de fogo, e quatro da guarda ficam atrás. Mais tarde o bando chega pela estrada,
## em levas, e não passa das estacas; quem o vence é pago pelo capitão. De manhã a rua abre de novo. Só
## existe com o jogador perto. Lugares em metros do meio do portão (leste, para fora). Números do
## Claude, dono não escolheu.

signal barred
signal won

const MODELS: String = "res://art/glasshaven/%s.gltf"
const WEEK: int = 7
## O dia da semana, contado do primeiro dia de jogo, e as horas do céu: barrar e atacar.
const DAY_OF_WEEK: int = 2
const BARS_AT: float = 0.47
const COMES_AT: float = 0.55
const WAKE_DISTANCE: float = 210.0
const SLEEP_DISTANCE: float = 250.0
const LOOK_SECONDS: float = 0.5
const BELL: AudioStream = preload("res://art/audio/church_bell.wav")
const BELL_AT: Vector3 = Vector3(0.0, 9.0, -4.0)
const ALARM_STROKES: int = 8
const END_STROKES: int = 3
const STROKE_SECONDS: float = 0.75
## Peça, lugar e giro em graus. Entre as estacas do leste e o muro passa uma pessoa.
const BARRIER: Array[Array] = [
	["siege_stakes", Vector2(-1.75, 5.3), 5.0],
	["siege_stakes", Vector2(0.95, 5.5), -4.0],
	["siege_stakes", Vector2(-5.0, 7.4), 24.0],
	["siege_stakes", Vector2(5.2, 7.2), -26.0],
	["yard_cart", Vector2(-1.4, 1.2), 78.0],
	["wall_casks", Vector2(2.6, 1.0), 180.0],
	["siege_brazier", Vector2(-4.6, 5.6), 0.0],
	["siege_brazier", Vector2(4.5, 5.4), 0.0],
]
const HAUL_FROM: float = 9.0
const HAUL_SECONDS: float = 2.2
const HAUL_GAP: float = 0.55
## A brasa do cesto, mais alta que a de uma fogueira no chão.
const FIRE_LIFT: float = 0.72
## Quem guarda: lugar e arma; o primeiro é o capitão.
const GUARDS: Array[Array] = [
	[Vector2(0.2, 2.9), PostSoldier.Arm.SHEATHED_SWORD],
	[Vector2(-1.9, 3.6), PostSoldier.Arm.SPEAR],
	[Vector2(1.5, 3.8), PostSoldier.Arm.SPEAR],
	[Vector2(2.7, 3.4), PostSoldier.Arm.SWORD_AND_SHIELD],
]
const WAVES: Array[Array] = [
	[
		Creature.Species.GOBLIN_RAGGED,
		Creature.Species.GOBLIN_RAGGED,
		Creature.Species.GOBLIN_RAGGED
	],
	[Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN],
	[Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN, Creature.Species.GOBLIN],
]
## De onde saem, na estrada; mais longe se o jogador está lá fora.
const COMES_FROM: Vector2 = Vector2(44.0, 66.0)
const HERO_OUTSIDE: float = 22.0
const GATHERS_AT: float = 15.0
const SPREAD: float = 3.1
const PEN_HALF: float = 18.0
const PEN_FROM: float = 9.0
const PEN_TO: float = 74.0
## A leva seguinte vem quando sobram estes; vendo o jogador perto assim, partem para cima.
const LAST_ONES: int = 1
const SEES_AT: float = 34.0
const COINS: int = 180
const XP: float = 240.0
const THANKS: String = "They run! Look at them run!\nGlasshaven eats at your table tonight."
const THANKS_SECONDS: float = 9.0

var is_barred: bool = false
var is_fighting: bool = false
var foes: Array[Creature] = []

var _ground: Callable
var _is_water: Callable
var _day_night: DayNightCycle
var _listener: Node3D
var _origin: Vector3
var _works: Node3D
var _kit: Array[Resource] = []
var _wave: int = 0
var _won_on: int = -1


## origin: o meio do portão no mundo, no nível da rua.
func _init(
	origin: Vector3,
	ground: Callable,
	is_water: Callable,
	day_night: DayNightCycle,
	listener: Node3D
) -> void:
	name = "Siege"
	_origin = origin
	_ground = ground
	_is_water = is_water
	_day_night = day_night
	_listener = listener


func _ready() -> void:
	var clock: Timer = Timer.new()

	clock.wait_time = LOOK_SECONDS
	clock.autostart = true
	clock.timeout.connect(look_around)
	add_child(clock)


static func is_siege_night(day: int, time_of_day: float) -> bool:
	return posmod(day, WEEK) == DAY_OF_WEEK and time_of_day >= BARS_AT


func look_around() -> void:
	if _day_night == null:
		return

	follow(
		SkyClock.day_index(
			_day_night.game_seconds, _day_night.cycle_seconds(), _day_night.start_time_of_day
		),
		_day_night.time_of_day()
	)


func follow(day: int, time_of_day: float) -> void:
	var away: float = _listener.global_position.distance_to(_origin)
	var is_on: bool = (
		is_siege_night(day, time_of_day) and away < (SLEEP_DISTANCE if is_barred else WAKE_DISTANCE)
	)

	if is_on != is_barred:
		if is_on:
			_bar_the_gate(day)
		else:
			_open_the_gate()

	if not is_barred:
		return

	if not is_fighting and _won_on != day and time_of_day >= COMES_AT:
		is_fighting = true
		_wave = 0
		_send_wave()
	elif is_fighting:
		_follow_fight(day)


func _follow_fight(day: int) -> void:
	if foes.size() <= LAST_ONES and _wave < WAVES.size():
		_send_wave()

	if foes.is_empty() and _wave >= WAVES.size():
		_win(day)

		return

	for foe in foes:
		if (
			foe.prey == null
			and foe.global_position.distance_to(_listener.global_position) < SEES_AT
		):
			foe.prey = _listener
			foe.alert()


## O ponto do mundo a tantos metros do portão, na rua ou, lá fora, no chão.
func _at(spot: Vector2) -> Vector3:
	var flat: Vector2 = Vector2(_origin.x + spot.x, _origin.z + spot.y)

	return Vector3(flat.x, maxf(float(_ground.call(flat.x, flat.y)), _origin.y), flat.y)


func _bar_the_gate(day: int) -> void:
	is_barred = true
	_works = Node3D.new()
	_works.name = "Works"
	add_child(_works)

	for index in BARRIER.size():
		_haul(BARRIER[index], index)

	if _kit.is_empty():
		_kit = PostSoldier.kit()

	for index in GUARDS.size():
		_works.add_child(_guard(index))

	if _won_on != day:
		_ring(ALARM_STROKES)

	barred.emit()


## Cada peça vem da rua, arrastada, uma depois da outra.
func _haul(entry: Array, index: int) -> void:
	var goods: String = entry[0]
	# As peças do quintal da cidade não têm versão de longe.
	var piece: Node3D = (
		BuiltPiece.raise(MODELS, goods)
		if goods.begins_with("siege")
		else (load(MODELS % goods) as PackedScene).instantiate()
	)
	var stands: Vector3 = _at(entry[1])
	var motion: Tween = create_tween()

	piece.position = stands + Vector3(0.0, 0.0, -HAUL_FROM)
	piece.rotation_degrees.y = entry[2]
	_works.add_child(piece)
	motion.tween_interval(HAUL_GAP * index)
	motion.tween_property(piece, "position", stands, HAUL_SECONDS).set_trans(Tween.TRANS_CUBIC)

	if goods == "siege_brazier":
		var fire: WildsCampFire = WildsCampFire.new()

		fire.position.y = FIRE_LIFT
		piece.add_child(fire)


func _guard(index: int) -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()

	soldier.name = "Guard%d" % index
	soldier.arm = GUARDS[index][1]
	soldier.has_helmet = index > 0
	soldier.sex = "female" if index % 2 == 0 else "male"
	soldier.hair_color = PlaceCrew.HAIR_COLORS[(index + 3) % PlaceCrew.HAIR_COLORS.size()]
	soldier.animation_offset_seconds = index * 0.8
	soldier.gives_way_to = _listener
	soldier.position = _at(GUARDS[index][0])

	if soldier.arm == PostSoldier.Arm.SWORD_AND_SHIELD:
		soldier.idle_animation = SoldierDrill.GUARD
	elif index == 0:
		soldier.idle_animation = &"ual2/Idle_FoldArms"

	return soldier


func _open_the_gate() -> void:
	is_barred = false
	is_fighting = false
	_works.queue_free()
	_works = null

	for foe in foes:
		foe.queue_free()

	foes.clear()


func _send_wave() -> void:
	var is_hero_out: bool = _listener.global_position.z - _origin.z > HERO_OUTSIDE
	var from: float = COMES_FROM.y if is_hero_out else COMES_FROM.x
	var band: Array = WAVES[_wave]

	for index in band.size():
		_send(band[index], (index - (band.size() - 1) * 0.5) * SPREAD, from + index * 1.7)

	_wave += 1


func _send(species: Creature.Species, aside: float, from: float) -> void:
	var foe: Creature = Creature.new()

	foe.species = species
	foe.ground = _ground
	foe.is_water = _is_water
	foe.group = foes
	foe.position = _at(Vector2(aside, from))
	foe.rotation.y = PI
	foe.pen = Rect2(_origin.x - PEN_HALF, _origin.z + PEN_FROM, PEN_HALF * 2.0, PEN_TO - PEN_FROM)
	foe.died.connect(foes.erase)
	foes.append(foe)
	add_child(foe)
	# Vêm correndo da estrada, e só no portão procuram por onde entrar. Depois do _ready, que faz
	# casa de onde o bicho nasceu.
	foe.home = _at(Vector2(aside, GATHERS_AT))
	foe.home_yaw = PI
	foe._mood = Creature.Mood.GO_HOME


func _win(day: int) -> void:
	is_fighting = false
	_won_on = day
	_ring(END_STROKES)
	_thank()
	get_tree().call_group(Inventory.GROUP, &"add_coins", COINS)
	get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", XP)
	won.emit()


func _thank() -> void:
	var words: Label3D = Label3D.new()

	words.text = THANKS
	words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	words.font_size = 44
	words.outline_size = 12
	words.pixel_size = CarvedStone.PIXEL
	words.position = _at(GUARDS[0][0]) + Vector3.UP * 2.35
	_works.add_child(words)
	get_tree().create_timer(THANKS_SECONDS).timeout.connect(words.queue_free)


func _ring(strokes: int) -> void:
	var bell: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	var motion: Tween = create_tween()

	bell.stream = BELL
	bell.pitch_scale = 1.25
	bell.unit_size = 40.0
	bell.max_distance = 420.0
	bell.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	bell.position = _origin + BELL_AT
	add_child(bell)

	for stroke in strokes:
		motion.tween_callback(bell.play)
		motion.tween_interval(STROKE_SECONDS)

	motion.tween_interval(4.0)
	motion.tween_callback(bell.queue_free)
