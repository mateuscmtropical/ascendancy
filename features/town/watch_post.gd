class_name WatchPost
extends Node3D
## Um posto de vigia do andar: muralha com passeio de tábua em volta, portão entre duas torres de
## guarita, torre redonda em cada canto e, no meio, a torre do farol com a escada por fora até o
## cesto de fogo (PostBeacon). Dentro, quartéis, estrebaria, forja, refeitório e alvos. No posto que
## os bandidos tomaram o muro caiu em sete lugares: dá para entrar sem ser pela porta.
## O chão é de WildsPostLayout, a guarnição de PostGarrison. Eixos: z para o portão. Peças:
## tools_src/build_posts.py. Lugares: números do Claude, o dono não escolheu. Referências: os fortes
## de Skyrim, os postos de Horizon e os faróis de O Senhor dos Anéis.

const MODELS: String = "res://art/posts/%s.gltf"
const PLAN_PATH: String = "res://art/posts/plan.json"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## Um lanço de muro como foi modelado, e quantos cabem no lado inteiro e em cada braço do portão.
const RUN: float = 8.0
const RUNS: int = 13
const ARM_RUNS: int = 6
## Até onde vão os lanços (a torre do canto toma o resto) e a meia largura do portão.
const REACH: float = 53.6
const GATE_HALF: float = 8.0
## Altura do passeio do muro e do alto da torre do farol.
const WALK: float = 4.92
const TOP: float = 17.03
## Lanços com a escada: lado (graus) e número.
const STAIRS: Array[Vector2i] = [Vector2i(-90, 10), Vector2i(180, 3), Vector2i(90, 4)]
## Lanços caídos do posto tomado.
const FALLEN: Array[Vector2i] = [
	Vector2i(-90, 2),
	Vector2i(-90, 3),
	Vector2i(-90, 7),
	Vector2i(180, 6),
	Vector2i(180, 9),
	Vector2i(90, 1),
	Vector2i(90, 8),
]
## A torre do farol de cada posto, que é a cara dele: a do norte tem o sino da nevasca, a do meio
## é dos bandidos, a do leste tem a guarita e a bandeira ("keep"). A escada, o alto e o cesto são os mesmos nas três.
const KEEPS: Dictionary[String, String] = {"North post": "keep_north", "Middle post": "keep_taken"}
const SIDES: Array[int] = [-90, 180, 90]
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.1
const LAMP_RANGE: float = 9.0
const FIRE_COLOR: Color = Color(1.0, 0.5, 0.2)
const CHEST_AT: Vector3 = Vector3(-3.2, TOP, 2.9)
const CHEST_LOOT: Dictionary[StringName, int] = {&"health_potion": 2, &"stamina_potion": 1}
const CHEST_COINS: int = 90
const TAKEN_LOOT: Dictionary[StringName, int] = {&"health_potion": 3, &"mana_crystal": 2}
const TAKEN_COINS: int = 260
## Quem pede os três fogos, à porta da torre do posto do norte.
const CAPTAIN_AT: Vector3 = Vector3(2.7, 0.0, -6.6)

var place: WildsPlace
var beacon: PostBeacon
var chest: DungeonChest
var captain: PostSoldier

var _plan: Dictionary = {}
var _lamps: Array[OmniLight3D] = []


func _init(of_place: WildsPlace, day_night: DayNightCycle) -> void:
	var middle: Vector2 = of_place.center

	place = of_place
	name = place.name.to_pascal_case()
	position = Vector3(middle.x, place.floor_at(middle.x, middle.y), middle.y)
	rotation.y = WildsPlaceSink.yaw_toward(WildsPlacePlan.side_toward(place, Vector2.ZERO))
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))

	for run in runs(is_taken()):
		_raise(run[0], run[1])

	for entry in WildsPostLayout.BUILDINGS:
		_raise(entry[0], _standing(Vector3(entry[1], 0.0, entry[2]), entry[3]))

	_raise_keep()

	if not _lamps.is_empty():
		add_child(LampRow.new(_lamps, day_night))


static func posts_among(places: Array[WildsPlace]) -> Array[WildsPlace]:
	return places.filter(
		func(one: WildsPlace) -> bool:
			return one.kind in [WildsPlace.Kind.POST, WildsPlace.Kind.POST_TAKEN]
	)


## O muro em volta: [peça, Transform3D] de cada lanço, torre, escada e do portão, nos eixos do
## posto. Rotação 0 olha para fora do lado do portão.
static func runs(taken: bool) -> Array[Array]:
	var found: Array[Array] = [
		[
			"post_gate_taken" if taken else "post_gate",
			_standing(Vector3(0.0, 0.0, WildsPostLayout.WALL), 0.0)
		]
	]
	var arm: float = (REACH - GATE_HALF) / ARM_RUNS

	for index in ARM_RUNS:
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = Vector3(
				side * (GATE_HALF + arm * (index + 0.5)), 0.0, WildsPostLayout.WALL
			)

			found.append(["post_wall", _standing(at, 0.0, arm / RUN)])

	for side in SIDES:
		for index in RUNS:
			found.append_array(_run_on(side, index, taken))

	for corner in 4:
		var turn: float = 90.0 * corner
		var at: Vector3 = Vector3(-WildsPostLayout.WALL, 0.0, WildsPostLayout.WALL)

		found.append(["post_tower", _standing(at.rotated(Vector3.UP, deg_to_rad(turn)), turn)])

	return found


func is_taken() -> bool:
	return place.kind == WildsPlace.Kind.POST_TAKEN


## O capitão fica no posto do norte dia e noite: é dele a missão dos três fogos.
func post_captain(listener: Node3D) -> void:
	captain = PostSoldier.new_soldier()
	captain.name = "Captain"
	captain.has_helmet = false
	captain.idle_animation = &"ual2/Idle_FoldArms"
	captain.gives_way_to = listener
	captain.position = CAPTAIN_AT
	add_child(captain)


static func _run_on(side: int, index: int, taken: bool) -> Array[Array]:
	var length: float = REACH * 2.0 / RUNS
	var out: Vector3 = Vector3(0.0, 0.0, WildsPostLayout.WALL)
	var along: Vector3 = Vector3(length * (index + 0.5) - REACH, 0.0, 0.0)
	var at: Vector3 = (out + along).rotated(Vector3.UP, deg_to_rad(side))
	var where: Transform3D = _standing(at, side, length / RUN)
	var number: Vector2i = Vector2i(side, index)

	if taken and FALLEN.has(number):
		return [["post_wall_broken", where]]

	if STAIRS.has(number):
		return [["post_wall_open", where], ["post_stair", where]]

	return [["post_wall", where]]


static func _standing(at: Vector3, degrees: float, stretch: float = 1.0) -> Transform3D:
	var turned: Basis = Basis(Vector3.UP, deg_to_rad(degrees))

	return Transform3D(turned * Basis.from_scale(Vector3(stretch, 1.0, 1.0)), at)


func _raise_keep() -> void:
	var at: Vector3 = Vector3(WildsPostLayout.KEEP.x, 0.0, WildsPostLayout.KEEP.y)
	var fire: Array = _plan["keep"]["beacon"][0]

	_raise(KEEPS.get(place.name, "keep"), _standing(at, 0.0))
	beacon = PostBeacon.new(place.name, TOP, fire[1])
	beacon.position = at + Vector3(fire[0], fire[1], fire[2])
	add_child(beacon)
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = TAKEN_LOOT if is_taken() else CHEST_LOOT
	chest.coins = TAKEN_COINS if is_taken() else CHEST_COINS
	chest.position = at + CHEST_AT
	add_child(chest)


## No posto tomado ninguém acende lanterna nem forja: o fogo ali é o dos bandidos, no pátio.
func _raise(piece: String, where: Transform3D) -> void:
	var built: Node3D = BuiltPiece.raise(MODELS, piece)
	var data: Dictionary = {} if is_taken() else _plan.get(piece, {})

	built.transform = where
	add_child(built)

	for lamp: Array in data.get("lamps", []):
		_lamps.append(BuiltPiece.lamp(where * _point(lamp), LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE))

	for fire: Array in data.get("fires", []):
		add_child(BuiltPiece.lamp(where * _point(fire), FIRE_COLOR, LAMP_ENERGY, LAMP_RANGE))

	for smoke: Array in data.get("smoke", []):
		var mouth: Marker3D = Marker3D.new()

		mouth.position = where * _point(smoke)
		mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
		add_child(mouth)


static func _point(entry: Array) -> Vector3:
	return Vector3(entry[0], entry[1], entry[2])
