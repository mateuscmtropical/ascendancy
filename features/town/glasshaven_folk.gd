class_name GlasshavenFolk
extends PlaceCrew
## A gente da primeira rua de Glasshaven, cada um fazendo uma coisa: a padeira no balcão, o vidreiro
## no forno, as sentinelas do portão, a feira e as conversas do largo, quem sobe e desce a rua e a
## menina da pipa na ponta quebrada do aqueduto. Quantos e onde: números do Claude.

const TALK_TURN_SECONDS: float = 4.0
const STEP_LOOK: Vector2 = Vector2(1.6, 3.0)
const GROUND_MASK: int = 1
const MAN: PackedScene = preload("res://art/characters/villager_male.gltf")
const WOMAN: PackedScene = preload("res://art/characters/villager_female.gltf")
const GUARD: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const TRAVELLER: PackedScene = preload("res://art/characters/adventurer_female.gltf")
const BARREL: PackedScene = preload("res://art/props/Barrel.gltf")
## body, lugar (leste, norte, altura), para onde olha (leste, norte), o que faz; opcionais: loja,
## fala (0 começa, 1 escuta), tamanho.
const STANDING: Array[Dictionary] = [
	{"body": GUARD, "at": Vector3(-3.6, -4.2, 0.0), "to": Vector2(-3.0, -20.0)},
	{"body": GUARD, "at": Vector3(3.6, -4.2, 0.0), "to": Vector2(3.0, -20.0)},
	{
		"body": WOMAN,
		"at": Vector3(-5.2, 28.1, 1.75),
		"to": Vector2(-5.2, 20.0),
		"shop": ShopCatalog.Shop.GENERAL,
	},
	{"body": MAN, "at": Vector3(-5.6, 24.2, 1.7), "to": Vector2(-5.2, 28.0)},
	{
		"body": MAN,
		"at": Vector3(12.8, 5.1, 0.0),
		"to": Vector2(12.7, 3.2),
		"idle": &"ual1/Idle_Torch",
	},
	{
		"body": TRAVELLER,
		"at": Vector3(17.9, 3.6, 0.0),
		"to": Vector2(18.4, 9.0),
		"shop": ShopCatalog.Shop.ALCHEMY,
	},
	{"body": WOMAN, "at": Vector3(-13.6, 83.5, 14.0), "to": Vector2(-5.0, 76.0), "turn": 0},
	{"body": MAN, "at": Vector3(-11.3, 81.0, 14.0), "to": Vector2(-13.6, 83.5), "turn": 1},
	{"body": MAN, "at": Vector3(2.2, 78.6, 14.0), "to": Vector2(1.0, 77.4), "turn": 0},
	{"body": WOMAN, "at": Vector3(1.0, 77.4, 14.0), "to": Vector2(2.2, 78.6), "turn": 1},
	{
		"body": WOMAN,
		"at": Vector3(-5.35, 71.74, 14.0),
		"to": Vector2(-5.35, 76.0),
		"idle": &"ual1/Sitting_Talking",
	},
	{
		"body": MAN,
		"at": Vector3(-4.55, 71.74, 14.0),
		"to": Vector2(-4.55, 76.0),
		"idle": &"ual1/Sitting_Idle",
	},
	{
		"body": WOMAN,
		"at": Vector3(41.9, -2.8, 19.5),
		"to": Vector2(52.0, -30.0),
		"idle": &"ual2/Idle_Rail",
		"size": 0.72,
	},
	{
		"body": MAN,
		"at": Vector3(40.0, 41.2, 8.0),
		"to": Vector2(60.0, 40.0),
		"idle": &"ual2/Idle_FoldArms",
	},
	{
		"body": WOMAN,
		"at": Vector3(12.8, 44.0, 9.2),
		"to": Vector2(11.2, 44.0),
		"idle": &"ual1/Crouch_Idle",
	},
	# A feira do largo: quem vende atrás da banca, quem compra na frente.
	{"body": WOMAN, "at": Vector3(-5.6, 87.0, 14.0), "to": Vector2(-5.4, 84.7), "turn": 0},
	{"body": MAN, "at": Vector3(-5.4, 84.7, 14.0), "to": Vector2(-5.6, 87.0), "turn": 1},
	{
		"body": MAN,
		"at": Vector3(2.46, 86.77, 14.0),
		"to": Vector2(1.5, 83.0),
		"idle": &"ual2/Idle_FoldArms",
	},
	{"body": WOMAN, "at": Vector3(-15.6, 79.4, 14.0), "to": Vector2(-13.1, 78.6), "turn": 0},
	{"body": TRAVELLER, "at": Vector3(-13.1, 78.6, 14.0), "to": Vector2(-15.6, 79.4), "turn": 1},
	{
		"body": MAN,
		"at": Vector3(-15.57, 72.41, 14.0),
		"to": Vector2(-10.0, 71.4),
		"idle": &"ual1/Sitting_Idle",
	},
	{"body": MAN, "at": Vector3(-5.2, 64.8, 14.0), "to": Vector2(-5.7, 67.2), "turn": 0},
	{"body": WOMAN, "at": Vector3(-5.7, 67.2, 14.0), "to": Vector2(-5.2, 64.8), "turn": 1},
	{
		"body": WOMAN,
		"at": Vector3(6.35, 70.85, 14.0),
		"to": Vector2(0.0, 68.0),
		"idle": &"ual2/Idle_FoldArms",
	},
	# A lavadeira no varal, o velho no banco do poço, quem descansa no largo e quem olha o vale.
	{
		"body": WOMAN,
		"at": Vector3(-16.0, 30.3, 1.7),
		"to": Vector2(-16.0, 34.0),
		"idle": &"ual1/Crouch_Idle",
	},
	{
		"body": MAN,
		"at": Vector3(-13.56, 22.3, 1.7),
		"to": Vector2(-5.0, 22.3),
		"idle": &"ual1/Sitting_Idle",
	},
	{
		"body": WOMAN,
		"at": Vector3(-0.76, 79.76, 14.0),
		"to": Vector2(2.0, 77.0),
		"idle": &"ual1/Sitting_Talking",
	},
	{
		"body": TRAVELLER,
		"at": Vector3(40.6, 45.6, 8.0),
		"to": Vector2(46.0, 51.0),
		"idle": &"ual2/Idle_Rail",
	},
]
## Quem anda pela rua: de que ponto a que ponto dela (0 a 1), metros para a esquerda, passo;
## opcional: a carga nas costas.
const WALKERS: Array[Dictionary] = [
	{"body": MAN, "from": 0.1, "to": 0.93, "side": 1.5, "speed": 1.2},
	{"body": WOMAN, "from": 0.95, "to": 0.2, "side": 1.3, "speed": 1.05},
	{"body": TRAVELLER, "from": 0.45, "to": 0.98, "side": -1.4, "speed": 1.35},
	{"body": MAN, "from": 0.42, "to": 0.08, "side": -1.7, "speed": 1.0, "load": BARREL},
]
## A pipa do aguadeiro: onde vai presa (o peito é para +Z) e o tamanho.
const LOAD_AT: Vector3 = Vector3(0.0, 0.98, -0.32)
const LOAD_SCALE: float = 0.55
const DOUBLE_BACK: int = 2

var street: Node3D


func _init() -> void:
	name = "Folk"


func _ready() -> void:
	super()
	look_around()


## Do jogador à rua, no plano; o lugar inteiro (a cidade) é grande demais para acordar por ele.
func _away_from(_place: WildsPlace) -> float:
	var here: Vector3 = listener.global_position

	return WildsPlace.distance_to_rect(GlasshavenSite.region(), here.x, here.z)


func _muster(_place: WildsPlace, crew: Node3D) -> void:
	for person in STANDING:
		_recruits.append(_stand.bind(crew, person))

	for walk in WALKERS:
		_recruits.append(_walk.bind(crew, walk))


func _stand(crew: Node3D, person: Dictionary) -> void:
	var villager: BeatWalker = _new_villager(crew, person["body"])
	var at: Vector3 = person["at"]
	var way: Vector2 = person["to"] - Vector2(at.x, at.y)
	var screen: ShopScreen = get_tree().get_first_node_in_group(ShopScreen.GROUP) as ShopScreen

	villager.idle_animation = person.get("idle", &"ual1/Idle")
	villager.body_scale = person.get("size", 1.0)
	villager.position = Glasshaven.spot(at.x, at.y, at.z)
	villager.rotation.y = atan2(way.x, -way.y)

	if person.has("turn"):
		villager.idle_animation = WalkingNpc.CHAT_ANIMATION
		villager.talk_turn_seconds = TALK_TURN_SECONDS
		villager.talks_first = person["turn"] == 0

	crew.add_child(villager)

	if person.has("shop") and screen != null:
		villager.add_child(ShopCounter.new(person["shop"], screen))


func _walk(crew: Node3D, walk: Dictionary) -> void:
	var villager: BeatWalker = _new_villager(crew, walk["body"])
	var beat: PackedVector2Array = beat_of(walk)
	var start: Vector3 = _point_beside(walk["from"], walk["side"])

	villager.beat = beat
	villager.stops = [0, beat.size() / DOUBLE_BACK]
	villager.walk_speed = walk["speed"]
	villager.position = start
	villager.ground = _ground_under.bind(villager)
	crew.add_child(villager)

	if walk.has("load"):
		_load_up(villager, walk["load"])


func _load_up(villager: Node3D, what: PackedScene) -> void:
	var load_carried: Node3D = what.instantiate()

	load_carried.name = "Load"
	load_carried.position = LOAD_AT
	load_carried.scale *= LOAD_SCALE
	villager.add_child(load_carried)


## Ida pelo lado dele da rua e volta pelo mesmo caminho, no mundo.
func beat_of(walk: Dictionary) -> PackedVector2Array:
	var count: int = ceili(absf(walk["to"] - walk["from"]) * GlasshavenSite.street().size() / 2.0)
	var way: Array[Vector2] = []
	var back: Array[Vector2]

	for index in count + 1:
		var share: float = lerpf(walk["from"], walk["to"], float(index) / count)
		var here: Vector3 = street.to_global(_point_beside(share, walk["side"]))

		way.append(Vector2(here.x, here.z))

	back.assign(way.slice(1, -1))
	back.reverse()

	return PackedVector2Array(way + back)


## O ponto da rua a share do comprimento dela, side metros à esquerda de quem sobe.
static func _point_beside(share: float, side: float) -> Vector3:
	var line: Array[Vector3] = GlasshavenSite.street()
	var spot: float = clampf(share, 0.0, 1.0) * (line.size() - 1)
	var first: int = mini(int(spot), line.size() - 2)
	var way: Vector3 = line[first + 1] - line[first]

	return (
		line[first].lerp(line[first + 1], spot - first)
		+ Vector3(way.z, 0.0, -way.x).normalized() * side
	)


## O chão debaixo de quem anda: por cima dele passam arcos, por isso o raio sai da cintura.
func _ground_under(x: float, z: float, villager: Node3D) -> float:
	var from: Vector3 = Vector3(x, villager.global_position.y + STEP_LOOK.x, z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * STEP_LOOK.y, GROUND_MASK
	)
	var hit: Dictionary = villager.get_world_3d().direct_space_state.intersect_ray(query)

	return hit["position"].y if not hit.is_empty() else NAN


func _new_villager(crew: Node3D, body: PackedScene) -> BeatWalker:
	var villager: BeatWalker = BeatWalker.new_walker(BeatWalker)
	var number: int = crew.get_child_count()

	villager.name = "Haven%d" % number
	villager.manner = &"glass"
	villager.body_scene = body
	villager.hair_color = HAIR_COLORS[number % HAIR_COLORS.size()]
	villager.animation_offset_seconds = number * 0.7
	villager.gives_way_to = listener
	villager.ready.connect(
		VillageFolk._dress.bind(villager, VillageFolk.DYES[number % VillageFolk.DYES.size()])
	)

	return villager
