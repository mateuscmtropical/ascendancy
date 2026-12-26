class_name BarrowFair
extends Node3D
## A feira nas costas da Old Barrow: a guardiã no sino, o mascate, quem viaja, as bancas em volta da
## árvore que nasceu no casco e as lanternas. É filha do tronco: tudo vai junto com ela. De longe
## só a árvore aparece. Lugares no tronco (x, y, z): números do Claude, dono não escolheu.

const KEEPER: String = "BarrowKeeper"
const PEDDLER: String = "BarrowPeddler"
const MINSTREL: String = "BarrowMinstrel"
const WALKING_NPC_SCENE: PackedScene = preload("res://features/hub/walking_npc.tscn")
const BODY_PATH: String = "res://art/characters/%s.gltf"
## Até aqui a gente e as miudezas aparecem; volta a sumir com folga.
const SIGHT: Vector2 = Vector2(190.0, 210.0)
const PEOPLE: Array[Dictionary] = [
	{
		"name": KEEPER,
		"body": "villager_female",
		"hair": Color("d8d2c4"),
		"spot": Vector3(-0.9, 16.0, 9.7),
		"facing": 0.0,
		"idle": &"ual2/Idle_FoldArms",
	},
	{
		"name": PEDDLER,
		"body": "villager_male",
		"hair": Color("7a3f1e"),
		"spot": Vector3(-4.7, 17.0, -0.4),
		"facing": 90.0,
		"idle": &"ual1/Idle",
	},
	{
		"name": "BarrowWeaver",
		"body": "adventurer_female",
		"hair": Color("2b1d14"),
		"spot": Vector3(4.7, 17.0, -1.6),
		"facing": -90.0,
		"idle": &"ual1/Idle_Talking",
	},
	{
		"name": "BarrowGuest",
		"body": "villager_male",
		"hair": Color("4a3426"),
		"spot": Vector3(2.7, 17.0, -1.9),
		"facing": 80.0,
		"idle": &"ual1/Idle_Talking",
	},
	{
		"name": "BarrowSleeper",
		"body": "villager_male",
		"hair": Color("8c8378"),
		"spot": Vector3(-0.55, 17.0, 3.8),
		"facing": 0.0,
		"idle": &"ual1/Sitting_Idle",
	},
	{
		"name": "BarrowGrandchild",
		"body": "villager_female",
		"hair": Color("7a5230"),
		"spot": Vector3(0.55, 17.0, 3.8),
		"facing": 0.0,
		"idle": &"ual1/Sitting_Talking",
	},
	{
		"name": "BarrowBaker",
		"body": "villager_female",
		"hair": Color("5b2f1a"),
		"spot": Vector3(-4.6, 17.0, -3.0),
		"facing": 90.0,
		"idle": &"ual1/Idle",
	},
	{
		"name": "BarrowGlassblower",
		"body": "villager_male",
		"hair": Color("2a2420"),
		"spot": Vector3(4.65, 17.0, -3.6),
		"facing": -90.0,
		"idle": &"ual2/Idle_FoldArms",
	},
	{
		"name": "BarrowCook",
		"body": "adventurer_male",
		"hair": Color("b06a2c"),
		"spot": Vector3(4.65, 17.0, 2.1),
		"facing": -90.0,
		"idle": &"ual1/Idle_Talking",
	},
	{
		"name": "BarrowEater",
		"body": "villager_female",
		"hair": Color("c99a4e"),
		"spot": Vector3(2.35, 17.0, 3.95),
		"facing": 150.0,
		"idle": &"ual1/Sitting_Talking",
	},
	{
		"name": MINSTREL,
		"body": "adventurer_male",
		"hair": Color("3a2a22"),
		"spot": Vector3(-3.7, 17.0, 3.9),
		"facing": 125.0,
		"idle": &"ual1/Idle",
	},
	{
		"name": "BarrowListener",
		"body": "adventurer_female",
		"hair": Color("8a4a2a"),
		"spot": Vector3(-2.0, 17.0, 2.9),
		"facing": -60.0,
		"idle": &"ual1/Idle_Talking",
	},
]
## Cena (ou peça pintada da vila, WildsPlaceShapes), lugar, giro em graus e tamanho.
const GOODS: Array[Array] = [
	["res://art/props/Stall_Empty.gltf", Vector3(-3.7, 17.0, -0.4), 90.0, 1.0],
	[&"stall_fruit", Vector3(-3.7, 17.0, -0.4), 90.0, 1.0],
	["res://art/props/Stall_Empty.gltf", Vector3(3.7, 17.0, -1.6), -90.0, 1.0],
	[&"stall_cloth", Vector3(3.7, 17.0, -1.6), -90.0, 1.0],
	["res://art/props/Stall_Empty.gltf", Vector3(-3.7, 17.0, -3.0), 90.0, 1.0],
	[&"stall_bread", Vector3(-3.7, 17.0, -3.0), 90.0, 1.0],
	["res://art/props/Stall_Empty.gltf", Vector3(3.7, 17.0, -3.75), -90.0, 1.0],
	["res://art/old_barrow/wares.gltf", Vector3.ZERO, 0.0, 1.0],
	["res://art/props/Stool.gltf", Vector3(2.35, 17.0, 3.95), 0.0, 0.8],
	["res://art/props/Stool.gltf", Vector3(3.8, 17.0, 3.4), 0.0, 0.8],
	["res://art/props/Barrel_Apples.gltf", Vector3(-4.75, 17.0, 0.75), 20.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", Vector3(4.6, 17.0, 0.6), 12.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", Vector3(-2.3, 13.2, -12.7), -8.0, 1.0],
	["res://art/props/Barrel.gltf", Vector3(-1.6, 13.2, -12.5), 0.0, 1.0],
	[&"flower_tub", Vector3(-2.6, 17.0, -5.3), 0.0, 0.8],
	[&"flower_tub", Vector3(2.6, 17.0, -5.3), 40.0, 0.8],
	[&"flower_tub", Vector3(-4.4, 17.0, 3.2), 70.0, 0.8],
	[&"flower_tub", Vector3(4.4, 17.0, 3.2), 10.0, 0.8],
	["res://art/old_barrow/bell.gltf", Vector3(0.0, 16.0, 10.6), 0.0, 1.0],
]
## A fumaça do caldeirão sai daqui (ChimneySmoke acha pelo grupo) e fica para trás com ela andando.
const KETTLE_MOUTH: Vector3 = Vector3(3.75, 18.0, 2.05)
## O banco da frente é uma tábua de caixote: a guardiã deixa quem viaja sentar de olho na estrada.
const SEAT: Vector3 = Vector3(0.0, 17.0, 3.55)
const SEAT_SIZE: Vector3 = Vector3(2.4, 0.44, 0.5)
## A árvore velha de copa aberta do campo, erguida para a câmera passar livre sob a copa (~4 m).
const TREE: WildsFlora.Kind = WildsFlora.Kind.OLD_TREE_WIDE
const TREE_SIZE: Vector3 = Vector3(0.62, 1.08, 0.62)
const TREE_AT: Vector3 = Vector3(0.0, 16.75, 1.2)
const TREE_BOX: Vector3 = Vector3(0.7, 4.0, 0.7)
const TREE_CAMERA_FADE: float = 2.6
const LANTERNS: Array[Vector3] = [
	Vector3(-4.3, 22.2, 4.6),
	Vector3(4.3, 22.2, 4.6),
	Vector3(4.3, 22.2, -4.8),
	Vector3(-4.3, 22.2, -4.8),
	Vector3(0.0, 21.4, 4.6),
	Vector3(4.3, 21.4, -0.1),
	Vector3(0.0, 21.4, -4.8),
	Vector3(-4.3, 21.4, -0.1),
	Vector3(0.0, 17.6, 10.6),
	Vector3(5.2, 17.0, -18.6),
]
## Onde a luz sai (só acende de noite, com os postes), alcance e força.
const LIGHTS: Array[Vector4] = [
	Vector4(0.0, 20.0, -1.4, 13.0), Vector4(0.0, 18.0, 10.0, 7.0), Vector4(4.4, 16.4, -15.0, 9.0)
]
const LIGHT_COLOR: Color = Color(1.0, 0.76, 0.45)
const LIGHT_ENERGY: float = 1.7
const BELL: AudioStream = preload("res://art/audio/church_bell.wav")
const BELL_PITCH: float = 1.7
const BELL_AT: Vector3 = Vector3(0.0, 17.4, 10.6)
const BELL_GAP_SECONDS: float = 0.8
## Toca a esta antecedência da saída, e quantas batidas.
const WARN_SECONDS: float = 25.0
const WARN_STROKES: int = 2

var _strokes: int = 0
var _wait: float = 0.0
var _last_left: float = 0.0


func _init() -> void:
	name = "Fair"

	for goods in GOODS:
		_put(goods[0], goods[1], goods[2], goods[3])

	for hook in LANTERNS:
		_put("res://art/old_barrow/lantern.gltf", hook, 0.0, 1.0)

	for light in LIGHTS:
		_light(light)

	_seat()
	_smoke()


func _ready() -> void:
	for person in PEOPLE:
		add_child(_person(person))


## A árvore fica fora da feira: ela é parte do perfil da colina, vista de longe.
static func tree() -> Node3D:
	var found: Node3D = Node3D.new()
	var trunk: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = TREE_BOX
	shape.shape = box
	shape.position = Vector3.UP * (TREE_BOX.y * 0.5 + 0.5)
	trunk.add_child(shape)
	found.add_child(trunk)
	found.position = TREE_AT

	for mesh: Mesh in WildsChunkContent.meshes_of(TREE):
		var part: MeshInstance3D = MeshInstance3D.new()

		part.mesh = WildsFoliage.pin_mesh_seed(mesh, Vector2(TREE_AT.x, TREE_AT.z), TREE_CAMERA_FADE)
		part.scale = TREE_SIZE
		found.add_child(part)

	return found


func follow(delta: float, away: float, moment: BarrowTimetable.Moment) -> void:
	var is_near: bool = away < (SIGHT.y if visible else SIGHT.x)

	if visible != is_near:
		visible = is_near
		process_mode = Node.PROCESS_MODE_INHERIT if is_near else Node.PROCESS_MODE_DISABLED

	_ring_for(delta, moment)


## strokes batidas do sino, uma depois da outra.
func ring(strokes: int) -> void:
	_strokes = strokes
	_wait = 0.0


func _ring_for(delta: float, moment: BarrowTimetable.Moment) -> void:
	var is_warning: bool = (
		moment.halt >= 0 and moment.seconds_left <= WARN_SECONDS and _last_left > WARN_SECONDS
	)

	_last_left = moment.seconds_left
	_wait -= delta

	if is_warning:
		ring(WARN_STROKES)

	if _strokes <= 0 or _wait > 0.0:
		return

	_strokes -= 1
	_wait = BELL_GAP_SECONDS

	if visible:
		var bell: AudioStreamPlayer3D = Destruction.play_sound_at(
			BELL, to_global(BELL_AT), 120.0, self
		)

		bell.pitch_scale = BELL_PITCH
		bell.unit_size = 26.0


func _person(person: Dictionary) -> WalkingNpc:
	var npc: WalkingNpc = WALKING_NPC_SCENE.instantiate()

	npc.name = person["name"]
	npc.body_scene = load(BODY_PATH % person["body"])
	npc.hair_color = person["hair"]
	npc.activity = WalkingNpc.Activity.STAND
	npc.idle_animation = person["idle"]
	npc.position = person["spot"]
	npc.rotation.y = deg_to_rad(person["facing"])

	return npc


## As bancas, os barris e os bancos barram o herói: caixas do próprio casco, que anda com eles.
func harden(hull: AnimatableBody3D) -> void:
	for index in GOODS.size():
		if BuiltPiece.is_solid(GOODS[index][0]):
			hull.add_child(BuiltPiece.solid_box(get_child(index) as Node3D))


func _put(what: Variant, at: Vector3, turn: float, size: float) -> void:
	var item: Node3D = (
		_painted(what) if what is StringName else (load(what) as PackedScene).instantiate()
	)

	item.position = at
	item.rotation.y = deg_to_rad(turn)
	item.scale *= size
	add_child(item)


static func _painted(shape: StringName) -> MeshInstance3D:
	var item: MeshInstance3D = MeshInstance3D.new()

	item.mesh = WildsPlaceShapes.mesh_of(shape)

	return item


func _light(light: Vector4) -> void:
	var lamp: OmniLight3D = OmniLight3D.new()

	lamp.position = Vector3(light.x, light.y, light.z)
	lamp.omni_range = light.w
	lamp.light_energy = LIGHT_ENERGY
	lamp.light_color = LIGHT_COLOR
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 120.0
	lamp.distance_fade_length = 40.0
	lamp.add_to_group(DayNightCycle.NIGHT_LIGHTS_GROUP)
	add_child(lamp)


func _smoke() -> void:
	var mouth: Marker3D = Marker3D.new()

	mouth.position = KETTLE_MOUTH
	mouth.scale = Vector3.ONE * 0.4
	mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
	add_child(mouth)


func _seat() -> void:
	var seat: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()

	box.size = SEAT_SIZE
	box.material = load("res://art/materials/camp_wood.tres")
	seat.mesh = box
	seat.position = SEAT + Vector3.UP * SEAT_SIZE.y * 0.5
	add_child(seat)
