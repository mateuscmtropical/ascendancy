class_name Anchorfoot
extends Node3D
## Anchorfoot e a Anchor Wall, na ravina da Key Road: o povoado em quatro patamares ao pé de 90 m
## de muralha, a argola em que a grande Corrente puxa e os elos que sobem dela até sumir no céu. O
## caminho escondido: a torre da esquerda até o passeio atrás da argola, a da direita até os sinos,
## e a sala que eles abrem. Eixos: o portão na origem, x à direita de quem olha a muralha, z para o
## povoado (AnchorGround.frame). Peças: tools_src/build_anchorfoot.py; lugares: números do Claude,
## o dono não escolheu. Referências: o castelo de Stormveil e a subida a Leyndell, em Elden Ring, e
## Kaer Trolde, em The Witcher 3.

const MODELS: String = "res://art/anchorfoot/%s.gltf"
const PLAN_PATH: String = "res://art/anchorfoot/plan.json"
const FARM_MODELS: String = "res://art/westfold/%s.gltf"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"

## Peça, x e z da porta, altura do patamar, giro (graus, 0 olha para longe da muralha, 90 para a
## direita).
const HOUSES: Array[Array] = [
	["house_long", -16.0, 128.0, 79.0, 90.0],
	["house_wide", -33.5, 128.0, 79.0, 78.0],
	["house_low", -32.0, 104.0, 79.0, 40.0],
	["house_gable", 15.0, 131.0, 86.0, -90.0],
	["house_long", 15.0, 114.5, 86.0, -90.0],
	["house_low", 28.0, 104.0, 86.0, -28.0],
	["house_tall", -15.0, 70.5, 91.0, 90.0],
	["house_gable", -15.0, 58.0, 91.0, 90.0],
	["smithy", -16.0, 42.0, 91.0, 90.0],
	["house_wide", -34.0, 62.0, 91.0, 62.0],
	["house_wide", 15.0, 72.0, 97.0, -90.0],
	["house_tall", 15.0, 58.5, 97.0, -90.0],
	["house_low", 33.0, 64.0, 97.0, -62.0],
	["house_gable", 31.0, 44.0, 97.0, -52.0],
	["house_gable", -21.0, 6.9, 95.0, 0.0],
	["house_long", 21.2, 7.1, 95.0, 0.0],
]
## Muros dos patamares de cima, de frente para os de baixo: x do meio, z, altura.
const ACROSS: Array[Vector3] = [
	Vector3(-38.0, 82.6, 91.0),
	Vector3(-30.0, 82.6, 91.0),
	Vector3(-22.0, 82.6, 91.0),
	Vector3(-10.0, 82.6, 91.0),
	Vector3(13.0, 86.6, 97.0),
	Vector3(25.0, 86.6, 97.0),
	Vector3(33.0, 86.6, 97.0),
	Vector3(41.0, 86.6, 97.0),
]
## As escadas compridas: x, z e altura do pé.
const STAIRS: Array[Vector3] = [Vector3(-16.0, 97.8, 79.0), Vector3(19.0, 101.8, 85.0)]
const STAIR_CLIMB: float = 12.0
const STAIR_RUN: float = 17.4
## Muros ao longo da estrada: de quanto em quanto, onde começam e acabam, e o desnível que os pede.
const ROADSIDE: float = 8.0
const ROADSIDE_FROM: float = 38.0
const ROADSIDE_TO: float = 138.0
const DROP: float = 1.1
const HOLD_AT: float = 6.3
const LEAN_AT: float = 7.4
## Postes de luz: z e lado da estrada.
const POSTS: Array[Vector2] = [
	Vector2(24.0, -1.0),
	Vector2(56.0, -1.0),
	Vector2(90.0, 1.0),
	Vector2(120.0, -1.0),
	Vector2(144.0, 1.0),
]
const POST_AT: float = 5.4
## E os dos patamares e da praça: direita, frente e giro.
const YARD_POSTS: Array[Vector3] = [
	Vector3(-20.0, 101.0, 0.0),
	Vector3(-27.0, 117.0, 90.0),
	Vector3(22.0, 124.0, 0.0),
	Vector3(-24.0, 55.0, 90.0),
	Vector3(20.5, 47.0, 0.0),
	Vector3(24.0, 79.0, 90.0),
	Vector3(-32.0, 12.0, 0.0),
	Vector3(33.0, 12.0, 90.0),
]
const GATE_LINK: float = 153.0
const REEVE_AT: Vector2 = Vector2(4.6, 15.5)
const REEVE_TURN: float = -0.45

## A Corrente: onde a argola prende, para onde puxa, o primeiro elo e a distância entre eles.
const STAPLE: Vector3 = Vector3(0.0, 40.0, 3.0)
const PULL: Vector3 = Vector3(0.0, 0.8660254, 0.5)
const FIRST_LINK: float = 67.0
const LINK_STEP: float = 69.0
const LINKS: int = 14
const LINKS_CLEAR: int = 7

const DOOR_AT: Vector3 = Vector3(0.0, 34.0, -4.5)
const DOOR_SINKS: float = 4.5
const DOOR_SECONDS: float = 5.0
const TOP_CHEST: Vector3 = Vector3(-44.0, 90.0, -14.5)
## A névoa da manhã, que fica no fundo da ravina até o sol passar por cima da muralha: de quanto em
## quanto na estrada e para os lados, tamanho de um novelo e quanto ela esconde.
const MIST_FROM: float = 6.0
const MIST_TO: float = 214.0
const MIST_STEP: Vector2 = Vector2(21.0, 17.0)
const MIST_SIZE: Vector2 = Vector2(46.0, 15.0)
const MIST_DENSITY: float = 0.42
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.3
const LAMP_RANGE: float = 9.0
const FIRE_COLOR: Color = Color(1.0, 0.5, 0.2)

var ground: Callable
var bells: AnchorBells
var door: Node3D
var folk: AnchorFolk
var guard: AnchorGuard
var chests: Array[DungeonChest] = []
var houses: Array[Node3D] = []

var _plan: Dictionary = {}
var _lamps: Array[OmniLight3D] = []


func _init(world_ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "Anchorfoot"
	ground = world_ground
	transform = AnchorGround.frame()
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	_raise_wall()
	_hang_chain()

	for entry in HOUSES:
		houses.append(
			_raise(entry[0], Vector3(entry[1], entry[3] - AnchorGround.LEVEL, entry[2]), entry[4])
		)

	_hold_terraces()
	_stand_posts()
	add_child(LampRow.new(_lamps, day_night))
	folk = AnchorFolk.new(self, day_night, listener)
	add_child(folk)
	_post_reeve()

	if listener != null:
		guard = AnchorGuard.new(self, listener)
		add_child(guard)
		add_child(ChainGroan.new(STAPLE, listener, [folk, guard]))

	GorgeRocks.stand(AnchorRocks.rocks_on(ground), self)
	add_child(AnchorDressing.new(self))

	if day_night != null:
		add_child(GroundMist.new(_mist_spots(), MIST_SIZE, MIST_DENSITY, day_night))


static func is_on(floor_index: int, clearing: WildsClearing) -> bool:
	return floor_index == 0 and clearing != null and clearing.trails != null


## Um ponto (à direita, à frente do portão) neste nó, no chão do mundo.
func spot(right: float, front: float) -> Vector3:
	var flat: Vector3 = transform * Vector3(right, 0.0, front)

	return Vector3(right, float(ground.call(flat.x, flat.z)) - position.y, front)


## Na praça ao pé da muralha, dia e noite: é ela quem pede a chave do andar (QuestCatalog).
func _post_reeve() -> void:
	var reeve: BeatWalker = WestfoldFolk.new_farmer(WestfoldFolk.WOMAN, 5)

	reeve.name = "Reeve"
	reeve.idle_animation = &"ual2/Idle_FoldArms"
	reeve.position = spot(REEVE_AT.x, REEVE_AT.y)
	reeve.rotation.y = REEVE_TURN
	add_child(reeve)


## Os elos, do primeiro ao que some no céu: a ponta de um passa por dentro do outro.
static func links() -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	var across: Vector3 = Vector3.RIGHT.cross(PULL)

	for index in LINKS:
		var wide: Vector3 = Vector3.RIGHT if index % 2 == 1 else across

		found.append(
			Transform3D(
				Basis(wide, PULL, wide.cross(PULL)),
				STAPLE + PULL * (FIRST_LINK + LINK_STEP * index)
			)
		)

	return found


func _raise_wall() -> void:
	for piece: String in ["wall", "stair_low", "stair_high"]:
		_raise(piece, Vector3.ZERO, 0.0)

	door = _raise("door", DOOR_AT, 0.0)
	bells = AnchorBells.new(MODELS)
	bells.solved.connect(_open_room)
	add_child(bells)

	if AnchorBells.was_solved():
		bells.is_solved = true
		_open_room()

	var room: Array = _plan["wall"]["room"][0]

	_hide(Vector3(room[0], room[1], room[2]), {&"colar_lua": 1, &"mana_crystal": 2}, 300)
	_hide(TOP_CHEST, {&"health_potion": 3, &"stamina_potion": 2}, 160)


func _hang_chain() -> void:
	var places: Array[Transform3D] = links()

	for index in places.size():
		var link: Node3D = BuiltPiece.raise(MODELS, "link", index < LINKS_CLEAR)

		link.transform = places[index]
		add_child(link)

		if index >= LINKS_CLEAR:
			for mesh: GeometryInstance3D in link.find_children(
				"*", "GeometryInstance3D", true, false
			):
				mesh.transparency = float(index - LINKS_CLEAR + 1) / (LINKS - LINKS_CLEAR + 1)

	var over: Vector2 = AnchorGround.road_at(GATE_LINK)

	_raise("gate_link", Vector3(over.x, over.y - AnchorGround.LEVEL, GATE_LINK), 0.0)


func _hold_terraces() -> void:
	for wall in ACROSS:
		_raise("terrace", Vector3(wall.x, wall.z - AnchorGround.LEVEL, wall.y), 0.0)

	for stair in STAIRS:
		_raise("long_stair", Vector3(stair.x, stair.z - AnchorGround.LEVEL, stair.y), 90.0)

	for side: float in [-1.0, 1.0]:
		var z: float = ROADSIDE_FROM

		while z <= ROADSIDE_TO:
			_hold_roadside(side, z)
			z += ROADSIDE


## O muro entre a estrada e o patamar daquele lado, de frente para o mais baixo dos dois.
func _hold_roadside(side: float, z: float) -> void:
	var road: Vector2 = AnchorGround.road_at(z)
	var level: float = pad_level(road.x + side * 14.0, z)

	if is_nan(level) or absf(level - road.y) < DROP:
		return

	if level > road.y:
		_raise(
			"terrace", Vector3(road.x + side * HOLD_AT, level - AnchorGround.LEVEL, z), -90.0 * side
		)

		return

	# O muro da beira desce com a estrada.
	var edge: Vector3 = Vector3(road.x + side * LEAN_AT, road.y - AnchorGround.LEVEL, z)
	var climb: float = AnchorGround.road_at(z + 1.0).y - AnchorGround.road_at(z - 1.0).y

	_raise("verge", edge, 90.0 * side).rotate_object_local(Vector3.BACK, -side * atan2(climb, 2.0))


## A altura do patamar naquele ponto; NAN fora deles.
static func pad_level(x: float, z: float) -> float:
	for pad in AnchorGround.PADS:
		if (pad[0] as Rect2).has_point(Vector2(x, z)):
			return pad[1]

	return NAN


func _stand_posts() -> void:
	var lamp: Array = (
		JSON.parse_string(FileAccess.get_file_as_string(Westfold.PLAN_PATH)) as Dictionary
	)["lamp"]["lamps"][0]

	var places: Array[Vector3] = YARD_POSTS.duplicate()

	for post in POSTS:
		var x: float = AnchorGround.road_at(post.x).x + post.y * POST_AT

		places.append(Vector3(x, post.x, 90.0 + 90.0 * post.y))

	for place in places:
		var piece: Node3D = BuiltPiece.raise(FARM_MODELS, "lamp", true, 160.0)

		piece.position = spot(place.x, place.y)
		piece.rotation_degrees.y = place.z
		add_child(piece)
		_light(piece.transform * Vector3(lamp[0], lamp[1], lamp[2]))


## Põe a peça e guarda as lanternas dela; as chaminés e o fogo ficam nela.
func _raise(piece: String, at: Vector3, turn: float) -> Node3D:
	var built: Node3D = BuiltPiece.raise(MODELS, piece)
	var data: Dictionary = _plan.get(piece, {})

	built.position = at
	built.rotation_degrees.y = turn
	add_child(built)

	for lamp: Array in data.get("lamps", []):
		_light(built.transform * Vector3(lamp[0], lamp[1], lamp[2]))

	for smoke: Array in data.get("smoke", []):
		var mouth: Marker3D = Marker3D.new()

		mouth.position = built.transform * Vector3(smoke[0], smoke[1], smoke[2])
		mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
		add_child(mouth)

	for fire: Array in data.get("fires", []):
		add_child(
			BuiltPiece.lamp(
				built.transform * Vector3(fire[0], fire[1], fire[2]),
				FIRE_COLOR,
				LAMP_ENERGY * 1.4,
				LAMP_RANGE
			)
		)

	return built


func _mist_spots() -> PackedVector3Array:
	var spots: PackedVector3Array = PackedVector3Array()
	var front: float = MIST_FROM

	while front <= MIST_TO:
		var shift: float = MIST_STEP.x * 0.5 * float(roundi(front / MIST_STEP.y) % 2)

		for column in range(-2, 3):
			var at: Vector3 = spot(
				AnchorGround.road_at(front).x + column * MIST_STEP.x + shift, front
			)

			spots.append(at)

		front += MIST_STEP.y

	return spots


func _light(at: Vector3) -> void:
	_lamps.append(BuiltPiece.lamp(at, LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE))


func _hide(at: Vector3, loot: Dictionary[StringName, int], coins: int) -> void:
	var chest: DungeonChest = DungeonChest.make(DungeonKit.of(CHEST_KIT))

	chest.loot = loot
	chest.coins = coins
	chest.position = at
	chests.append(chest)
	add_child(chest)


## A laje desce para dentro do chão e fica lá.
func _open_room() -> void:
	var below: float = DOOR_AT.y - DOOR_SINKS

	if not door.is_inside_tree():
		door.position.y = below

		return

	create_tween().tween_property(door, "position:y", below, DOOR_SECONDS).set_trans(
		Tween.TRANS_SINE
	)
