class_name Westfold
extends Node3D
## O elo partido da Corrente no alto do trigal de Westfold, com o moinho que o povo pôs a girar
## dentro dele e a fazenda ao pé. O caminho escondido: a escada do moinho até a galeria, um cesto
## das pás até a fenda da barra, a escada pregada no ferro até o topo (64 m), o baú do mirante e a
## prancha de onde se pula na meda de palha. Peças: tools_src/build_westfold.py; lugares: números do
## Claude, o dono não escolheu. Referências: as Torres Divinas e os moinhos de Elden Ring (o marco
## que se vê de longe e em que se sobe) e a fazenda de White Orchard, em The Witcher 3.

const MODELS: String = "res://art/westfold/%s.gltf"
const PLAN_PATH: String = "res://art/westfold/plan.json"
const HUB: Vector3 = Vector3(2.0, 29.0, -0.65)
## Peça, à direita e à frente do meio do elo (m, de quem olha de frente), giro em graus.
const PIECES: Array[Array] = [
	["link", 0.0, 0.0, 0.0],
	["link_stair", 0.0, 0.0, 0.0],
	["mill", 0.0, 0.0, 0.0],
	["threshing_floor", -8.0, 15.5, 0.0],
	["cottage", -22.5, 13.0, 62.0],
	["barn", 17.5, 23.0, -38.0],
	["granary", -15.5, -13.5, 24.0],
	["rick", 5.0, 11.8, 0.0],
	["rick", 12.6, 9.4, 70.0],
	["rick", -27.5, -2.0, 140.0],
	["rick", 27.0, -9.0, 200.0],
	["cart", 1.6, 24.0, 28.0],
	["lamp", -12.6, 24.2, 200.0],
	["lamp", 5.2, 19.6, 20.0],
	["lamp", -7.4, 2.6, 90.0],
]
## As que não mudam de altura com o chão: a escada é presa no elo, e o moinho gira dentro dele.
const ON_LINK: Array[String] = ["link", "link_stair", "mill"]
const SHARD_TURN: float = 25.0
## O vão aberto do celeiro, nos eixos dele (a frente é +z).
const BARN_ROOM: AABB = AABB(Vector3(-4.1, 0.0, -5.4), Vector3(8.2, 4.4, 5.6))
## Vãos de cerca de 3 m, em arco do outro lado do terreiro: de que ângulo a que ângulo (graus, 0 =
## direita, 90 = trás), a que distância.
const FENCE_RADIUS: float = 31.5
const FENCE_BAY: float = 3.0
const FENCE_ARCS: Array[Vector2] = [
	Vector2(24.0, 82.0), Vector2(98.0, 158.0), Vector2(196.0, 214.0)
]
const MILLER_AT: Vector2 = Vector2(0.6, 2.2)
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.3
const LAMP_RANGE: float = 9.0
## O baú do mirante, no tabuado do topo.
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## Against the west rail: in the corner by the stair it stood in the only way in.
const CHEST_AT: Vector3 = Vector3(3.0, 64.04, 1.7)
const CHEST_TURN: float = 90.0
const CHEST_LOOT: Dictionary[StringName, int] = {&"mana_crystal": 2, &"stamina_potion": 2}
const CHEST_COINS: int = 120

var chest: DungeonChest
var sails: MillSails
var folk: WestfoldFolk
var stray: StrayScarecrow
var miller: BeatWalker
## (x, z) -> chão do mundo.
var ground: Callable

var _plan: Dictionary = {}


func _init(world_ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	var lamps: Array[OmniLight3D] = []

	name = "Westfold"
	ground = world_ground
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	position = Vector3(
		WestfoldSite.MILL.x,
		ground.call(WestfoldSite.MILL.x, WestfoldSite.MILL.y),
		WestfoldSite.MILL.y
	)
	rotation.y = atan2(WestfoldSite.MILL_FACING.x, WestfoldSite.MILL_FACING.y)

	for entry in PIECES:
		lamps.append_array(_raise(entry))

	_drop_shard()
	_mirror_the_barn()
	_fence()
	sails = MillSails.new(MODELS)
	sails.position = HUB
	add_child(sails)
	add_child(LampRow.new(lamps, day_night))
	_hide_chest()
	_stand_crow_posts()
	stray = StrayScarecrow.new(ground, day_night, listener)
	stray.transform = transform.affine_inverse() * stray.transform
	add_child(stray)
	folk = WestfoldFolk.new(self, day_night, listener)
	add_child(folk)
	_post_miller()
	add_child(WheatFire.new(miller, listener))


## Os cercados dos espantalhos e dos Linkmites, para CreatureRings. walked: o chão com as crateras.
func beast_pens(walked: Callable) -> Array[CreaturePen]:
	var found: Array[CreaturePen] = ThresherField.all_on(walked)

	found.append(LinkmiteDen.new(walked))
	found.map(add_child)

	return found


## Um ponto do terreiro (à direita, à frente) neste nó, no chão do mundo.
func spot(right: float, front: float) -> Vector3:
	var flat: Vector3 = transform * Vector3(right, 0.0, front)

	return Vector3(right, float(ground.call(flat.x, flat.z)) - position.y, front)


## Põe a peça e devolve as lanternas dela.
func _raise(entry: Array) -> Array[OmniLight3D]:
	var piece: Node3D = BuiltPiece.raise(MODELS, entry[0])
	var found: Array[OmniLight3D] = []
	var data: Dictionary = _plan.get(entry[0], {})

	piece.position = Vector3.ZERO if entry[0] in ON_LINK else spot(entry[1], entry[2])
	piece.rotation_degrees.y = entry[3]
	add_child(piece)

	for at: Array in data.get("lamps", []):
		var lamp: Vector3 = piece.transform * Vector3(at[0], at[1], at[2])

		found.append(BuiltPiece.lamp(lamp, LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE))

	for at: Array in data.get("smoke", []):
		var mouth: Marker3D = Marker3D.new()

		mouth.position = piece.transform * Vector3(at[0], at[1], at[2])
		mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
		add_child(mouth)

	return found


func _drop_shard() -> void:
	var piece: Node3D = BuiltPiece.raise(MODELS, "shard")
	var at: Vector2 = WestfoldSite.SHARD

	piece.position = transform.affine_inverse() * Vector3(at.x, ground.call(at.x, at.y), at.y)
	piece.rotation_degrees.y = SHARD_TURN
	add_child(piece)


## Dentro do celeiro o reflexo vem do próprio celeiro, não do céu.
## ponytail: retrato único, tirado quando ele aparece; se de noite brilhar, refazer ao anoitecer.
func _mirror_the_barn() -> void:
	var barn: Node3D = get_node("Barn") as Node3D
	var probe: ReflectionProbe = ReflectionProbe.new()

	probe.position = BARN_ROOM.get_center()
	probe.size = BARN_ROOM.size
	probe.interior = true
	probe.box_projection = true
	probe.max_distance = BARN_ROOM.size.length()
	barn.add_child(probe)


func _fence() -> void:
	for arc in FENCE_ARCS:
		var count: int = roundi(deg_to_rad(arc.y - arc.x) * FENCE_RADIUS / FENCE_BAY)

		for bay in count:
			_put_bay(arc, count, bay)


func _put_bay(arc: Vector2, count: int, bay: int) -> void:
	var piece: Node3D = BuiltPiece.raise(MODELS, "fence", true, 160.0)
	var start: Vector3 = _on_arc(lerpf(arc.x, arc.y, float(bay) / count))
	var end: Vector3 = _on_arc(lerpf(arc.x, arc.y, float(bay + 1) / count))
	var along: Vector3 = end - start

	piece.position = start
	piece.basis = Basis(along.normalized(), Vector3.UP, along.cross(Vector3.UP).normalized())
	add_child(piece)


func _on_arc(degrees: float) -> Vector3:
	var turn: float = deg_to_rad(degrees)

	return spot(cos(turn) * FENCE_RADIUS, -sin(turn) * FENCE_RADIUS)


## Na porta do moinho, dia e noite: é ele quem pede a missão (QuestCatalog).
func _post_miller() -> void:
	miller = WestfoldFolk.new_farmer(WestfoldFolk.MAN, 3)
	miller.name = "Miller"
	miller.idle_animation = &"ual2/Idle_FoldArms"
	miller.position = spot(MILLER_AT.x, MILLER_AT.y)
	add_child(miller)


func _hide_chest() -> void:
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = CHEST_LOOT
	chest.coins = CHEST_COINS
	chest.position = CHEST_AT
	chest.rotation_degrees.y = CHEST_TURN
	add_child(chest)


## As cruzes dos espantalhos, que ficam no campo quando eles saem andando.
func _stand_crow_posts() -> void:
	for place in ThresherField.posts():
		var piece: Node3D = BuiltPiece.raise(MODELS, "crow_post", true, 180.0)

		piece.position = (
			transform.affine_inverse() * Vector3(place.x, ground.call(place.x, place.y), place.y)
		)
		piece.rotation.y = ThresherField.facing_at(place) - rotation.y
		add_child(piece)
