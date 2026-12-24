class_name EastwaterWell
extends Node3D
## O chafariz do largo de Eastwater, seco desde que os arcos pararam: a zeladora do poço, que pede a
## missão (QuestCatalog.Quest.WATER), os baldes em fila e quem olha a bacia vazia. Quando a água
## chega pelo aqueduto (ArchesWater.arrived) a bacia enche, os jatos sobem e a gente passa a buscar
## água, lavar e conversar em volta dele; fica assim nas próximas sessões. Lugares em metros a leste
## e ao sul do chafariz: números do Claude, o dono não escolheu.

const FOUNTAIN: PackedScene = preload("res://features/hub/props/fountain_small.tscn")
const VILLAGE: String = "East village"
## O marco do largo (WildsVillageDressing): para fora do portão, e de lado.
const AT: Vector2 = Vector2(1.5, -1.0)
## Os nós do chafariz que são água: os que têm uma destas palavras no nome.
const WET: Array[String] = ["Water", "Splash", "Spray"]
const FILL_SECONDS: float = 7.0
const BASIN: String = "BasinWater"
const EMPTY: float = 0.32
const KEEPER_AT: Vector2 = Vector2(-2.7, -2.5)
const BUCKET: String = "res://art/props/Bucket_Wooden_1.gltf"
## Onde (leste, sul) e giro: a fila de quem esperou.
const BUCKETS: Array[Vector3] = [
	Vector3(2.35, 1.15, 20.0),
	Vector3(2.2, 1.75, 75.0),
	Vector3(2.75, 1.6, 140.0),
	Vector3(2.9, 2.3, 10.0),
]
const MAN: PackedScene = WestfoldFolk.MAN
const WOMAN: PackedScene = WestfoldFolk.WOMAN
const DRY_FOLK: Array[Dictionary] = [
	{
		"body": WOMAN,
		"at": Vector2(3.3, 0.2),
		"to": Vector2(0.0, 0.0),
		"idle": &"ual2/Idle_FoldArms",
	},
	{"body": MAN, "at": Vector2(0.4, -3.7), "to": Vector2(1.9, -3.3), "turn": 0},
	{"body": WOMAN, "at": Vector2(1.9, -3.3), "to": Vector2(0.4, -3.7), "turn": 1},
]
const WET_FOLK: Array[Dictionary] = [
	{
		"body": WOMAN,
		"at": Vector2(2.75, 0.3),
		"to": Vector2(0.0, 0.0),
		"idle": &"ual1/Fixing_Kneeling",
	},
	{
		"body": MAN,
		"at": Vector2(-1.6, 2.2),
		"to": Vector2(0.0, 0.0),
		"idle": &"ual1/Crouch_Idle",
	},
	{"body": MAN, "at": Vector2(0.4, -3.7), "to": Vector2(1.9, -3.3), "turn": 0},
	{"body": WOMAN, "at": Vector2(1.9, -3.3), "to": Vector2(0.4, -3.7), "turn": 1},
	{
		"body": WOMAN,
		"at": Vector2(-3.0, 1.4),
		"to": Vector2(0.0, 0.0),
		"idle": &"ual1/Idle_Talking",
		"size": 0.7,
	},
]
## Da rua de pedra ao chafariz, com o balde, e de volta.
const FETCHING: Array[Array] = [
	[Vector2(-2.9, 0.0), Vector2(-12.5, 1.0), Vector2(-28.5, 3.5), Vector2(-44.5, 6.0)],
	[Vector2(3.4, 2.9), Vector2(15.4, -1.2), Vector2(31.4, -3.6), Vector2(47.4, -6.0)],
]

var is_wet: bool = false
var keeper: BeatWalker
var folk: WestfoldFolk
var fountain: Node3D = FOUNTAIN.instantiate()
var ground: Callable

var _full: float


## place: a vila; world_ground: (x, z) -> chão.
func _init(
	place: WildsPlace, world_ground: Callable, day_night: DayNightCycle, listener: Node3D
) -> void:
	var middle: Vector2 = WildsVillagePlan.of(place).at(AT.x, AT.y)

	name = "EastwaterWell"
	ground = world_ground
	position = Vector3(middle.x, float(ground.call(middle.x, middle.y)), middle.y)
	add_child(fountain)
	_full = (fountain.get_node(BASIN) as Node3D).position.y
	_show_water(false)
	_line_up_buckets()
	keeper = WestfoldFolk.new_farmer(WOMAN, 3)
	keeper.name = "Wellkeeper"
	keeper.idle_animation = &"ual2/Idle_FoldArms"
	keeper.gives_way_to = listener
	keeper.position = spot(KEEPER_AT.x, KEEPER_AT.y)
	keeper.rotation.y = atan2(KEEPER_AT.x, KEEPER_AT.y)
	add_child(keeper)

	if listener != null:
		folk = WestfoldFolk.new(self, day_night, listener)
		folk.standing = DRY_FOLK
		folk.walks = []
		add_child(folk)


static func place_among(places: Array[WildsPlace]) -> WildsPlace:
	for place in places:
		if place.name == VILLAGE:
			return place

	return null


## Um ponto (a leste, ao sul do chafariz) neste nó, no chão do mundo.
func spot(east: float, south: float) -> Vector3:
	var height: float = ground.call(position.x + east, position.z + south)

	return Vector3(east, height - position.y, south)


## A água chegou. at_once: já corria quando o jogo abriu.
func fill(at_once: bool = false) -> void:
	if is_wet:
		return

	is_wet = true
	keeper.idle_animation = &"ual1/Idle_Talking"

	if folk != null:
		# Quem já está de pé fica; os novos vêm quando o herói voltar.
		folk.standing = WET_FOLK
		folk.walks = FETCHING

	if at_once or not is_inside_tree():
		_show_water(true)

		return

	var basin: Node3D = fountain.get_node(BASIN)

	basin.show()
	basin.position.y = EMPTY
	(
		create_tween()
		. tween_property(basin, "position:y", _full, FILL_SECONDS)
		. set_trans(Tween.TRANS_SINE)
		. finished
		. connect(_show_water.bind(true))
	)


func _show_water(is_on: bool) -> void:
	for node in fountain.find_children("*", "Node3D", true, false):
		if WET.any(func(word: String) -> bool: return String(node.name).contains(word)):
			(node as Node3D).visible = is_on

	var sound: AudioStreamPlayer3D = fountain.get_node("WaterSound")

	sound.autoplay = is_on

	if sound.is_inside_tree():
		sound.playing = is_on


func _line_up_buckets() -> void:
	for place in BUCKETS:
		var bucket: Node3D = (load(BUCKET) as PackedScene).instantiate()

		bucket.position = spot(place.x, place.y)
		bucket.rotation_degrees.y = place.z
		add_child(bucket)

		for mesh: MeshInstance3D in bucket.find_children("*", "MeshInstance3D", true, false):
			mesh.visibility_range_end = WildsPlaceParts.SMALL_RANGE
