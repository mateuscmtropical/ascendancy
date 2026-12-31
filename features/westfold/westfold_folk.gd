class_name WestfoldFolk
extends PlaceCrew
## A gente da fazenda do elo: de dia ceifam, batem o trigo, conversam no terreiro; ao anoitecer
## recolhem (só com o herói longe, para ninguém sumir na frente dele). O moleiro, que pede a missão,
## fica na porta dia e noite e não é daqui (Westfold). Lugares em metros à direita e à frente do
## meio do elo: números do Claude.

const MAN: PackedScene = preload("res://art/characters/villager_male.gltf")
const WOMAN: PackedScene = preload("res://art/characters/villager_female.gltf")
const TALK_TURN_SECONDS: float = 4.0
const DUSK: float = 0.5
## Mais perto que isto, quem já está de pé fica.
const IN_SIGHT: float = 70.0
## Corpo, onde (direita, frente), para onde olha, o que faz; opcionais: fala (0 começa), tamanho.
const STANDING: Array[Dictionary] = [
	{
		"body": WOMAN,
		"at": Vector2(-10.4, 17.2),
		"to": Vector2(-8.0, 14.0),
		"idle": &"ual2/Farm_Harvest"
	},
	{
		"body": MAN,
		"at": Vector2(-5.0, 14.6),
		"to": Vector2(-8.6, 16.6),
		"idle": &"ual2/TreeChopping"
	},
	{"body": MAN, "at": Vector2(11.4, 20.4), "to": Vector2(9.8, 22.2), "turn": 0},
	{"body": WOMAN, "at": Vector2(9.8, 22.2), "to": Vector2(11.4, 20.4), "turn": 1},
	{
		"body": WOMAN,
		"at": Vector2(-15.4, 17.0),
		"to": Vector2(-8.0, 15.0),
		"idle": &"ual2/Idle_FoldArms"
	},
	{
		"body": MAN,
		"at": Vector2(3.4, 25.8),
		"to": Vector2(1.6, 24.0),
		"idle": &"ual2/Walk_Carry",
		"size": 0.98,
	},
]
## Quem anda: os pontos do caminho, ida e volta.
const WALKS: Array[Array] = [
	[Vector2(15.0, 17.4), Vector2(6.0, 17.0), Vector2(-3.0, 19.8), Vector2(-14.0, 19.0)],
	[Vector2(-3.0, 4.4), Vector2(-2.2, 9.0), Vector2(1.4, 16.0), Vector2(-4.0, 28.0)],
]

## Outro povoado põe aqui os seus (AnchorFolk).
var local_manner: StringName = &"field"
var standing: Array[Dictionary] = STANDING
var walks: Array[Array] = WALKS

var _farm: Node3D
var _day_night: DayNightCycle


func _init(farm: Node3D, day_night: DayNightCycle, who: Node3D) -> void:
	name = "Folk"
	_farm = farm
	_day_night = day_night
	listener = who
	places = [WildsPlace.new()]


static func new_farmer(body: PackedScene, number: int) -> BeatWalker:
	var farmer: BeatWalker = BeatWalker.new_walker(BeatWalker)

	farmer.body_scene = body
	farmer.hair_color = HAIR_COLORS[number % HAIR_COLORS.size()]
	farmer.animation_offset_seconds = number * 0.7
	farmer.ready.connect(
		VillageFolk._dress.bind(farmer, VillageFolk.DYES[number % VillageFolk.DYES.size()])
	)

	return farmer


func _away_from(_place: WildsPlace) -> float:
	var away: float = listener.global_position.distance_to(_farm.global_position)
	var is_night: bool = _day_night != null and _day_night.lamp_amount() > DUSK

	return INF if is_night and away > IN_SIGHT else away


func _muster(_place: WildsPlace, crew: Node3D) -> void:
	if _away_from(_place) == INF:
		return

	for index in standing.size():
		_recruits.append(_stand.bind(crew, index))

	for index in walks.size():
		_recruits.append(_walk.bind(crew, index))


func _stand(crew: Node3D, index: int) -> void:
	_stand_as(crew, index, standing[index])


func _stand_as(crew: Node3D, index: int, person: Dictionary) -> void:
	var farmer: BeatWalker = new_farmer(person["body"], index)
	var at: Vector2 = person["at"]
	var way: Vector2 = person["to"] - at

	farmer.name = "Farmer%d" % index
	farmer.gives_way_to = listener
	farmer.idle_animation = person.get("idle", &"ual1/Idle")
	farmer.body_scale = person.get("size", 1.0)
	farmer.position = _farm.spot(at.x, at.y)
	farmer.rotation.y = atan2(way.x, way.y)

	if person.has("turn"):
		farmer.idle_animation = WalkingNpc.CHAT_ANIMATION
		farmer.talk_turn_seconds = TALK_TURN_SECONDS
		farmer.talks_first = person["turn"] == 0

	farmer.manner = local_manner
	crew.add_child(farmer)


func _walk(crew: Node3D, index: int) -> void:
	var farmer: BeatWalker = new_farmer(MAN if index == 0 else WOMAN, index + 7)
	farmer.manner = local_manner
	var way: Array = walks[index].map(_on_map)
	var back: Array = way.slice(1, -1)

	back.reverse()
	farmer.name = "Hand%d" % index
	farmer.gives_way_to = listener
	farmer.ground = _farm.ground
	farmer.beat = PackedVector2Array(way + back)
	farmer.stops = [0, way.size() - 1]
	farmer.position = _farm.spot(walks[index][0].x, walks[index][0].y)
	crew.add_child(farmer)


func _on_map(at: Vector2) -> Vector2:
	var here: Vector3 = _farm.to_global(Vector3(at.x, 0.0, at.y))

	return Vector2(here.x, here.z)
