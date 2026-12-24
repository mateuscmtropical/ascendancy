class_name DrownedLink
extends Node3D
## O Grande Lago: o elo da Corrente que caiu na ilha e ficou de pé, um arco de 60 m, e o que existe
## em volta dele. Da Lakeside Halt uma fila de lanternas leva ao trapiche; a barca (LakeFerry)
## atravessa até a ilha, onde dorme a companheira da Old Barrow (LakeSleeper). Pescadores nas pontas
## dos trapiches, garças de lanterna no raso (LanternHeron) e a névoa que fica na água até o sol
## subir. Desenho em docs/review/andar1_completo.md §6.4. Eixos: o meio da ilha na origem, à altura
## da água; x a leste, z ao sul. Lugares: números do Claude, o dono não escolheu.

const MODELS: String = "res://art/lake/%s.gltf"
const PLAN_PATH: String = "res://art/lake/plan.json"
const CHAIN_MODELS: String = "res://art/anchorfoot/%s.gltf"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## Altura do trapiche sobre a água, um lanço dele e o meio da cabeceira.
const DECK: float = 0.95
const RUN: float = 6.0
## Os trapiches: x, z de onde começa na margem, lanços e para onde vai (1 = sul, -1 = norte).
const NORTH: Vector4 = Vector4(6.0, -770.0, 6.0, 1.0)
const SOUTH: Vector4 = Vector4(6.0, -104.5, 5.0, -1.0)
## Meia barca mais a folga até a ponta do trapiche.
const BERTH: float = 5.75
const LINK_AT: Vector3 = Vector3(58.0, 15.5, 30.0)
const LINK_LEAN: float = 9.0
const LINK_TURN: float = 24.0
## A cabeça: ângulo no mapa (0 = leste, -90 = norte), distância do meio e altura sobre a água; e
## quanto ela se vira para o lado por onde a barca chega.
const FACE: Vector3 = Vector3(-105.0, 134.0, 2.6)
const FACE_TURN: float = 25.0
const CHEST_AT: Vector2 = Vector2(57.0, 33.0)
const CHEST_LOOT: Dictionary[StringName, int] = {&"mana_crystal": 3, &"health_potion": 2}
const CHEST_COINS: int = 240
## O pé do cabo que desce do alto do elo, na areia ao lado do trapiche.
const CABLE_FOOT: Vector2 = Vector2(17.0, -106.0)
## A Old Barrow responde ao elo depois disto.
const ANSWER_SECONDS: float = 5.0
const BOATS: Array[Vector3] = [Vector3(19.0, -757.5, 70.0), Vector3(-13.0, -752.0, -15.0)]
## Garças: x, z e giro. O chão ali fica pouco abaixo da água.
const HERONS: Array[Vector3] = [
	Vector3(-26.0, -754.5, 200.0),
	Vector3(-34.0, -753.0, 160.0),
	Vector3(39.0, -753.5, 140.0),
	Vector3(62.0, -751.0, 230.0),
	Vector3(-58.0, -752.0, 180.0),
	Vector3(24.0, -126.5, 20.0),
	Vector3(58.0, -113.0, -30.0),
]
const LAMPS_FROM: Vector2 = Vector2(8.0, -882.0)
const LAMP_STEPS: int = 6
## A pinguela do caminho sobre o riacho que desce para o lago, de margem a margem.
const BRIDGE_FROM: Vector2 = Vector2(7.0, -878.0)
const BRIDGE_TO: Vector2 = Vector2(7.0, -858.0)
const BRIDGE_RUNS: int = 3
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.42)
const LAMP_ENERGY: float = 2.2
const LAMP_RANGE: float = 9.0
const BELL_SOUND: AudioStream = preload("res://art/audio/church_bell.wav")
const CALL: String = "Ring for the ferry"
const CALL_REACH: float = 2.2
## Quem pesca: x a partir do meio da cabeceira, z, giro e corpo.
const FISHERS: Array[Array] = [
	[NORTH, -2.55, 0.9, -90.0, WestfoldFolk.MAN],
	[NORTH, 2.55, -0.9, 90.0, WestfoldFolk.WOMAN],
	[SOUTH, -2.55, 0.9, 90.0, WestfoldFolk.MAN],
]
const MIST_STEP: Vector2 = Vector2(58.0, 46.0)
const MIST_SIZE: Vector2 = Vector2(92.0, 11.0)
const MIST_DENSITY: float = 0.34
const MIST_WIDE: int = 4

var ferry: LakeFerry
var sleeper: LakeSleeper
var link: Node3D
var chest: DungeonChest
var climb: LinkClimb
var bells: Array[DungeonSwitch] = []
var herons: Array[LanternHeron] = []
## Quem responde ao elo, de longe (a Old Barrow); sem ninguém, silêncio.
var answer: Callable

var _terrain: WildsTerrain
var _day_night: DayNightCycle
var _listener: Node3D
var _plan: Dictionary = {}
var _lamps: Array[OmniLight3D] = []
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _init(terrain: WildsTerrain, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "DrownedLink"
	_terrain = terrain
	_day_night = day_night
	_listener = listener
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	position = Vector3(WildsGreatLake.CENTER.x, terrain.great_lake.water, WildsGreatLake.CENTER.y)
	_stand_link()
	_lay_sleeper()
	_open_climb()
	_build_jetty(NORTH)
	_build_jetty(SOUTH)
	_build_footbridge()
	_launch_ferry()
	_leave_things()
	_light_the_way()
	add_child(LampRow.new(_lamps, day_night))

	for heron in HERONS:
		_stand_heron(heron)

	for fisher in FISHERS:
		_sit_fisher(fisher)

	if day_night != null:
		add_child(GroundMist.new(_mist_spots(), MIST_SIZE, MIST_DENSITY, day_night))


static func is_on(terrain: WildsTerrain) -> bool:
	return terrain.great_lake != null


## O meio da cabeceira de um trapiche, nos eixos do lago.
static func head_of(jetty: Vector4) -> Vector3:
	return Vector3(jetty.x, DECK, jetty.y + jetty.w * RUN * (jetty.z + 0.5))


## Onde a barca para, encostada na cabeceira.
static func berth_of(jetty: Vector4) -> Vector3:
	return (
		head_of(jetty) * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, 0.0, jetty.w * (RUN * 0.5 + BERTH))
	)


func _ground(x: float, z: float) -> float:
	return _terrain.height_at(position.x + x, position.z + z) - position.y


func _stand_link() -> void:
	link = BuiltPiece.raise(CHAIN_MODELS, "link")
	link.position = LINK_AT
	link.rotation_degrees = Vector3(0.0, LINK_TURN, LINK_LEAN)
	add_child(link)
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = CHEST_LOOT
	chest.coins = CHEST_COINS
	chest.position = Vector3(CHEST_AT.x, _ground(CHEST_AT.x, CHEST_AT.y), CHEST_AT.y)
	add_child(chest)


func _lay_sleeper() -> void:
	var way: Vector2 = Vector2.from_angle(deg_to_rad(FACE.x))

	sleeper = LakeSleeper.new(_listener)
	sleeper.position = Vector3(way.x * FACE.y, FACE.z, way.y * FACE.y)
	sleeper.rotation.y = atan2(way.x, way.y) - deg_to_rad(FACE_TURN)
	sleeper.rose.connect(_startle_herons)
	sleeper.called.connect(_wait_for_answer.bind(true))
	add_child(sleeper)


func _open_climb() -> void:
	var where: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(LINK_TURN)), LINK_AT)
	var foot: Vector3 = Vector3(CABLE_FOOT.x, _ground(CABLE_FOOT.x, CABLE_FOOT.y), CABLE_FOOT.y)

	climb = LinkClimb.new(where, foot, _day_night)
	climb.hang_basket(Transform3D(Basis.IDENTITY, position) * where, position + foot, _listener)
	climb.struck.connect(_on_struck)
	add_child(climb)


## O elo tocou: as garças levantam e a que dorme abre os olhos.
func _on_struck() -> void:
	_startle_herons()

	if not sleeper.is_awake and not sleeper.is_stirring:
		sleeper.stir()

	_wait_for_answer(false)


func _startle_herons() -> void:
	for heron in herons:
		if not heron.is_away:
			heron.take_off()


## A Old Barrow responde daqui a pouco: ao elo só de noite, à companheira a qualquer hora.
func _wait_for_answer(is_kin: bool) -> void:
	if answer.is_valid():
		get_tree().create_timer(ANSWER_SECONDS).timeout.connect(answer.bind(is_kin))


func _build_jetty(jetty: Vector4) -> void:
	# A cabeceira aberta para a água é -z da peça do Blender, +z aqui.
	var turn: float = 0.0 if jetty.w > 0.0 else PI

	for index in int(jetty.z):
		_raise("jetty", Vector3(jetty.x, DECK, jetty.y + jetty.w * RUN * (index + 0.5)), turn)

	_raise("jetty_head", head_of(jetty), turn)


func _build_footbridge() -> void:
	var from: Vector3 = Vector3(BRIDGE_FROM.x, _ground(BRIDGE_FROM.x, BRIDGE_FROM.y), BRIDGE_FROM.y)
	var to: Vector3 = Vector3(BRIDGE_TO.x, _ground(BRIDGE_TO.x, BRIDGE_TO.y), BRIDGE_TO.y)
	var along: Basis = Basis.looking_at(from - to)
	var stretch: float = from.distance_to(to) / BRIDGE_RUNS / RUN

	for index in BRIDGE_RUNS:
		var run: Node3D = _raise("jetty", from.lerp(to, (index + 0.5) / BRIDGE_RUNS), 0.0)

		run.basis = along * Basis.from_scale(Vector3(1.0, 1.0, stretch))


func _launch_ferry() -> void:
	var ends: Array[Vector3] = [position + berth_of(NORTH), position + berth_of(SOUTH)]
	var built: Node3D = BuiltPiece.raise(MODELS, "ferry")
	var ferryman: BeatWalker = WestfoldFolk.new_farmer(WestfoldFolk.MAN, 4)
	var lamps: Array[OmniLight3D] = []

	ferry = LakeFerry.new(ends, _listener)
	# Em coordenadas do mundo: quem está em cima é levado pela física dela.
	ferry.top_level = true
	_harden(ferry, built)
	ferry.add_child(built)
	ferryman.name = "Ferryman"
	ferryman.idle_animation = &"ual2/Idle_FoldArms"
	ferryman.position = Vector3(-1.35, 0.62, -3.6)
	ferry.add_child(ferryman)

	for lamp: Array in _plan["ferry"]["lamps"]:
		lamps.append(
			BuiltPiece.lamp(Vector3(lamp[0], lamp[1], lamp[2]), LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE)
		)

	ferry.add_child(LampRow.new(lamps, _day_night))
	add_child(ferry)
	_voice.stream = BELL_SOUND
	_voice.pitch_scale = 1.7
	_voice.volume_db = -8.0
	_voice.max_distance = 160.0
	add_child(_voice)

	for side in 2:
		var jetty: Vector4 = [NORTH, SOUTH][side]
		var bell: DungeonSwitch = DungeonSwitch.make(CALL, CALL_REACH, 1.8)

		bell.position = head_of(jetty) + Vector3(0.0, 0.0, -jetty.w * 1.2)
		bell.used.connect(_ring.bind(side))
		bell.is_used = side == 0
		bells.append(bell)
		add_child(bell)

	ferry.arrived.connect(_on_arrived)


## Um sino só chama quando a barca está do outro lado.
func _on_arrived(side: int) -> void:
	bells[side].is_used = true
	bells[1 - side].reset()


func _ring(side: int) -> void:
	_voice.position = bells[side].position

	if is_inside_tree():
		_voice.play()

	ferry.call_to(side)


## As caixas da peça passam para o corpo que anda: parado dentro de quem anda, não leva ninguém.
static func _harden(body: AnimatableBody3D, built: Node3D) -> void:
	for still: StaticBody3D in built.find_children("*", "StaticBody3D", true, false):
		for shape: CollisionShape3D in still.find_children("*", "CollisionShape3D", true, false):
			var moved: CollisionShape3D = CollisionShape3D.new()

			moved.shape = shape.shape
			moved.transform = still.transform * shape.transform
			body.add_child(moved)

		still.free()


func _leave_things() -> void:
	for boat in BOATS:
		_raise(
			"rowboat",
			Vector3(boat.x, maxf(_ground(boat.x, boat.y) + 0.16, 0.0), boat.y),
			deg_to_rad(boat.z)
		)


## As lanternas da parada até o trapiche, uma de cada lado do caminho, viradas para ele.
func _light_the_way() -> void:
	var goal: Vector2 = Vector2(NORTH.x, NORTH.y - 6.0)

	for index in LAMP_STEPS:
		var aside: float = 2.6 if index % 2 == 0 else -2.6
		var spot: Vector2 = LAMPS_FROM.lerp(goal, float(index) / (LAMP_STEPS - 1))
		var foot: Vector3 = Vector3(spot.x + aside, _ground(spot.x + aside, spot.y), spot.y)

		_raise("lamp_post", foot, PI if aside > 0.0 else 0.0)


func _stand_heron(spot: Vector3) -> void:
	var glow: Array = _plan["heron"]["lamps"][0]
	var foot: float = clampf(_ground(spot.x, spot.y), -0.35, 0.4)
	var home: Transform3D = Transform3D(
		Basis(Vector3.UP, deg_to_rad(spot.z)), Vector3(spot.x, foot + 0.38, spot.y)
	)
	var heron: LanternHeron = LanternHeron.new(
		home, Vector3(glow[0], glow[1], glow[2]), _day_night, _listener
	)

	herons.append(heron)
	add_child(heron)


func _sit_fisher(entry: Array) -> void:
	var fisher: BeatWalker = WestfoldFolk.new_farmer(entry[4], int(entry[3]) + 91)
	var jetty: Vector4 = entry[0]

	fisher.name = "Fisher"
	fisher.idle_animation = &"ual2/Idle_FoldArms"
	fisher.gives_way_to = _listener
	fisher.position = head_of(jetty) + Vector3(entry[1], 0.0, entry[2])
	fisher.rotation_degrees.y = entry[3]
	add_child(fisher)
	# A vara fica encostada no corrimão, com a linha na água.
	_raise("rod", fisher.position, fisher.rotation.y)


func _raise(piece: String, at: Vector3, turn: float) -> Node3D:
	var built: Node3D = BuiltPiece.raise(MODELS, piece)

	built.position = at
	built.rotation.y = turn
	add_child(built)

	for lamp: Array in (_plan[piece] as Dictionary).get("lamps", []):
		_lamps.append(
			BuiltPiece.lamp(
				built.transform * Vector3(lamp[0], lamp[1], lamp[2]),
				LAMP_COLOR,
				LAMP_ENERGY,
				LAMP_RANGE
			)
		)

	return built


## Novelos sobre a água, dos dois lados do caminho da barca.
func _mist_spots() -> PackedVector3Array:
	var spots: PackedVector3Array = PackedVector3Array()
	var front: float = NORTH.y + RUN

	while front < SOUTH.y:
		for column in range(-MIST_WIDE, MIST_WIDE + 1):
			var shift: float = MIST_STEP.x * 0.5 * float(roundi(front / MIST_STEP.y) % 2)

			spots.append(Vector3(column * MIST_STEP.x + shift, 0.0, front))

		front += MIST_STEP.y

	return spots
