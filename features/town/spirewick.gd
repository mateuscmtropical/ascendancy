class_name Spirewick
extends Node3D
## Spirewick, a cidade-jardim em roda da Agulha: uma torre de 98 m como uma vela, com 78 janelas de
## vitral que acendem uma por uma ao anoitecer e uma escada em caracol por fora até os sinos. As
## casas, o muro e as praças são da planta (WildsSpirePlan) e entram com os pedaços do mundo; aqui
## fica o que é uma peça só: a Agulha, as capelas, os portões, o tanque, o sino novo na fundição, as
## luzes, a gente e a chama que se leva da Primeira Vela ao Pavio (SpireFlame).
## Peças: tools_src/build_spirewick.py. Eixos: a Agulha na origem, x a leste, z ao sul. Lugares e
## prêmio são números do Claude; o dono não escolheu nenhum.

const MODELS: String = "res://art/spirewick/%s.gltf"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## Raio da Agulha em cada altura: o mesmo PROFILE de tools_src/spire_tower.py.
const PROFILE: Array[Vector2] = [
	Vector2(0.0, 17.6),
	Vector2(4.0, 15.7),
	Vector2(10.0, 13.7),
	Vector2(20.0, 11.5),
	Vector2(32.0, 9.7),
	Vector2(46.0, 8.25),
	Vector2(58.0, 7.3),
	Vector2(62.0, 7.1),
]
## As capelas ao pé dela: ângulo (contra o relógio, 0 a leste) e distância.
const CHAPELS: Array[float] = [315.0, 0.0, 45.0, 135.0, 180.0, 225.0]
const CHAPEL_AT: float = 26.5
const WATER: ShaderMaterial = preload("res://art/materials/water.tres")
const WATER_RADIUS: float = 6.75
const WATER_LEVEL: float = 0.27
const WATER_SOUND: AudioStream = preload("res://art/audio/fountain_loop.wav")
const BELL_SOUND: AudioStream = preload("res://art/audio/church_bell.wav")
const GREAT_BELL: Vector3 = Vector3(0.0, 70.6, 0.0)
const BELL_HEARD_TO: float = 420.0
## Depois de aceso o Pavio: batidas do sino, de quanto em quanto, e a festa das luzes.
const PEALS: int = 7
const PEAL_SECONDS: float = 2.3
const FEAST_SECONDS: float = 90.0
const SWING: float = 26.0
const ROOM_LAMPS: Array[Vector3] = [
	Vector3(0.0, 7.6, 0.0), Vector3(6.0, 5.0, 4.4), Vector3(-6.0, 5.0, 4.4), Vector3(0.0, 5.0, -7.0)
]
const ROOM_COLOR: Color = Color(1.0, 0.7, 0.38)
const ROOM_ENERGY: float = 2.6
const ROOM_REACH: float = 13.0
const LAMP_GLOW: float = 3.55
const LAMPS_AT_ONCE: int = 16
## De cada tantas casas uma tem fumaça na chaminé.
const SMOKE_STEP: int = 5
const KEEPER_AT: Vector3 = Vector3(3.6, 0.0, 24.6)
const CHEST_AT: Vector3 = Vector3(0.0, 62.0, -4.2)
const CHEST_LOOT: Dictionary[StringName, int] = {&"mana_crystal": 3, &"health_potion": 3}
const CHEST_COINS: int = 220

var spire: Node3D
var great_bell: Node3D
var lights: SpireLights
var flame: SpireFlame
var folk: SpireFolk
var keeper: BeatWalker
var chest: DungeonChest

var _place: WildsPlace
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _init(place: WildsPlace, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "Spirewick"
	_place = place
	position = Vector3(
		place.center.x, place.floor_at(place.center.x, place.center.y), place.center.y
	)
	_raise_spire()
	_raise_gates()
	_fill_pond()
	_raise("bell_frame", _flat(WildsSpirePlan.square_at(WildsSpirePlan.FOUNDRY)), 45.0)
	lights = SpireLights.new(day_night)
	add_child(lights)
	add_child(_street_lamps(day_night, listener))
	_smoke()
	folk = SpireFolk.new(place, listener)
	add_child(folk)
	flame = SpireFlame.new(listener)
	flame.climbed.connect(lights.carry_to)
	flame.went_out.connect(lights.carry_to.bind(0.0))
	flame.lit.connect(_feast)
	lights.is_wick_lit = flame.is_lit
	add_child(flame)
	_post_keeper(listener)
	add_child(SpireVespers.new(day_night, listener, _peal))


func _ready() -> void:
	# O caderno das missões entra na cena depois da cidade.
	if flame.is_lit:
		_tell_the_quest.call_deferred()


## Raio do corpo da Agulha na altura `height`.
static func radius_at(height: float) -> float:
	for index in range(1, PROFILE.size()):
		if height < PROFILE[index].x:
			var low: Vector2 = PROFILE[index - 1]
			var high: Vector2 = PROFILE[index]

			return lerpf(low.y, high.y, clampf(inverse_lerp(low.x, high.x, height), 0.0, 1.0))

	return PROFILE[-1].y


func _raise_spire() -> void:
	spire = _raise("spire", Vector3.ZERO, 0.0)

	for degrees in CHAPELS:
		var turn: float = deg_to_rad(degrees)
		var out: Vector3 = Vector3(cos(turn), 0.0, -sin(turn))

		_raise("chapel", out * CHAPEL_AT, degrees)
		add_child(
			BuiltPiece.lamp(
				out * (CHAPEL_AT - 0.4) + Vector3.UP * 2.4, ROOM_COLOR, ROOM_ENERGY * 0.7, 6.0
			)
		)

	for spot in ROOM_LAMPS:
		add_child(BuiltPiece.lamp(spot, ROOM_COLOR, ROOM_ENERGY, ROOM_REACH))

	great_bell = _raise("bell", GREAT_BELL, 0.0)
	_voice.stream = BELL_SOUND
	_voice.pitch_scale = 0.7
	_voice.max_distance = BELL_HEARD_TO
	_voice.unit_size = 40.0
	_voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	great_bell.add_child(_voice)


func _raise_gates() -> void:
	for quarter in 4:
		var way: Vector2 = Vector2.from_angle(PI * 0.5 * quarter)

		_raise(
			"wall_gate",
			_flat(way * WildsSpirePlan.WALL),
			rad_to_deg(WildsPlaceSink.yaw_toward(way))
		)


## O tanque das ninfeias, com a água do jogo (respingo, anéis) e a voz da fonte.
func _fill_pond() -> void:
	var at: Vector3 = _flat(WildsSpirePlan.square_at(WildsSpirePlan.POND))
	var pool: WaterPool = WaterPool.new()
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	_raise("basin", at, 0.0)
	disc.top_radius = WATER_RADIUS
	disc.bottom_radius = WATER_RADIUS
	disc.height = 0.02
	disc.radial_segments = 48
	disc.rings = 1
	disc.material = WATER
	sheet.mesh = disc
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.radius = WATER_RADIUS
	pool.depth = 0.3
	pool.surface_material = WATER
	pool.position = at + Vector3.UP * WATER_LEVEL
	pool.add_child(sheet)
	add_child(pool)
	voice.stream = WATER_SOUND
	voice.max_distance = 26.0
	voice.volume_db = -10.0
	voice.autoplay = true
	voice.position = at + Vector3.UP * 1.6
	add_child(voice)


func _street_lamps(day_night: DayNightCycle, listener: Node3D) -> HavenAlleyLights:
	var spots: PackedVector3Array = PackedVector3Array()
	var layout: WildsSpireLayout = _place.layout as WildsSpireLayout
	var lamps: HavenAlleyLights

	for spot in layout.lamps:
		spots.append(Vector3(spot.x, LAMP_GLOW, spot.y))

	lamps = HavenAlleyLights.new(_place, spots, LAMPS_AT_ONCE, listener, day_night)
	lamps.name = "StreetLamps"

	return lamps


func _smoke() -> void:
	var layout: WildsSpireLayout = _place.layout as WildsSpireLayout

	for index in range(0, layout.houses.size(), SMOKE_STEP):
		var lot: WildsPlaceLot = layout.houses[index]
		var part: int = layout.house_parts[index]
		var stack: Vector3 = WildsSpireParts.HOMES[part]["chimney"]
		var yaw: float = WildsPlaceSink.yaw_toward(lot.facing)
		var front: Vector2 = lot.at(0.0, 0.0) - _place.center
		var mouth: Marker3D = Marker3D.new()

		mouth.position = (
			Vector3(front.x, WildsSpireParts.eave_of(part) + stack.z + 0.6, front.y)
			+ Basis(Vector3.UP, yaw) * Vector3(stack.x, 0.0, -stack.y)
		)
		mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
		add_child(mouth)


## Quem guarda a Primeira Vela e pede a chama no Pavio (QuestCatalog), à porta dia e noite.
func _post_keeper(listener: Node3D) -> void:
	keeper = WestfoldFolk.new_farmer(WestfoldFolk.WOMAN, 5)
	keeper.name = "Keeper"
	keeper.idle_animation = &"ual2/Idle_FoldArms"
	keeper.gives_way_to = listener
	keeper.position = KEEPER_AT
	add_child(keeper)


func _raise(piece: String, at: Vector3, turn: float) -> Node3D:
	var built: Node3D = BuiltPiece.raise(MODELS, piece)

	built.position = at
	built.rotation_degrees.y = turn
	add_child(built)

	return built


static func _flat(spot: Vector2) -> Vector3:
	return Vector3(spot.x, 0.0, spot.y)


## O Pavio pega: a Agulha inteira acende, o sino grande toca e o prêmio aparece no campanário.
func _feast() -> void:
	lights.celebrate(FEAST_SECONDS)
	_tell_the_quest()
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = CHEST_LOOT
	chest.coins = CHEST_COINS
	chest.position = CHEST_AT
	add_child(chest)
	_peal(PEALS)


func _tell_the_quest() -> void:
	if is_inside_tree():
		get_tree().call_group(QuestLog.GROUP, &"achieve", QuestCatalog.Quest.WICK)


## Toca o sino grande tantas vezes; devolve quantos segundos isso leva.
func _peal(strokes: int) -> float:
	var motion: Tween

	if not is_inside_tree():
		return 0.0

	motion = create_tween()

	for peal in strokes:
		var side: float = -1.0 if peal % 2 == 1 else 1.0

		motion.tween_callback(_voice.play)
		(
			motion
			. tween_property(great_bell, "rotation:x", deg_to_rad(SWING * side), PEAL_SECONDS)
			. set_trans(Tween.TRANS_SINE)
			. set_ease(Tween.EASE_IN_OUT)
		)

	motion.tween_property(great_bell, "rotation:x", 0.0, PEAL_SECONDS)

	return strokes * PEAL_SECONDS
