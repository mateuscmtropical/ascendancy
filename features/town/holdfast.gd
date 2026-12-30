class_name Holdfast
extends Node3D
## Holdfast: a vila nas raízes da árvore que cresceu por dentro de um elo caído da Corrente. Quem
## mora ali acredita que, enquanto a árvore segurar o elo, a Corrente não se parte de todo. A
## escada sobe por uma raiz, passa debaixo do ferro, dá três voltas no tronco e acaba num mirante
## em cima do elo; uma raiz faz de ponte sobre a garganta e a queda; as casas têm telha verde de
## cobre, as da encosta são tocas. Peças: tools_src/build_holdfast.py; o chão: HoldfastGround.
## Eixos: o pé da árvore na origem, x a leste, z ao sul. Lugares: números do Claude, o dono não
## escolheu. Referências: a Árvore Sussurrante de The Witcher 3, a Haligtree de Elden Ring e a
## Árvore Deku de Zelda (docs/review/andar1_completo.md).

const MODELS: String = "res://art/holdfast/%s.gltf"
const LAKE_MODELS: String = "res://art/lake/%s.gltf"
const PLAN_PATH: String = "res://art/holdfast/plan.json"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## As peças que já nascem nos eixos da árvore.
const WAYS: Array[String] = ["climb", "root_bridge", "slabs", "lights"]
## Peça, ângulo no mapa (graus, 0 = leste, 90 = norte), distância do tronco até a porta, e se a
## porta olha para fora (as tocas da encosta) em vez de para a árvore.
const HOUSES: Array[Array] = [
	["house_tall", 109.0, 63.0, false],
	["house_wide", 127.0, 63.5, false],
	["burrow", 144.0, 64.0, false],
	["house_long", 163.0, 63.5, false],
	["burrow", 205.0, 63.5, false],
	["house_low", 221.0, 63.5, false],
	["house_wide", 237.0, 64.5, false],
	["house_tall", 272.0, 63.0, false],
	["house_low", 288.0, 63.5, false],
	["house_low", 66.0, 64.0, false],
	["burrow", 111.0, 49.0, true],
	["burrow", 73.0, 49.0, true],
	["burrow", 172.0, 49.5, true],
	["burrow", 224.0, 49.0, true],
	["burrow", 268.0, 49.5, true],
]
## Tendas e o pátio da tinta: peça, x, z e giro (0 olha para o sul).
const YARDS: Array[Array] = [
	["stall_cloth", -10.4, -60.2, 28.0],
	["stall_food", 10.8, -60.6, -28.0],
	["dye_yard", 46.8, 46.8, -138.0],
]
## O píer: a ponta na margem, quantos lanços e a altura da água.
const PIER: Vector2 = Vector2(115.0, -80.0)
const PIER_RUNS: int = 3
const RUN: float = 6.0
const DECK: float = 0.95
const DECK_LEVEL: float = HoldfastGround.WATER - HoldfastGround.TOP + DECK
const KEEPERS: Array[Array] = [
	[0, ShopCatalog.Shop.GENERAL, WestfoldFolk.WOMAN],
	[1, ShopCatalog.Shop.PEDDLER, WestfoldFolk.MAN]
]
const KEEPER_BACK: float = 0.7
const SHRINE: Vector3 = Vector3(0.0, 0.0, -9.7)
const LISTEN_AT: Vector3 = Vector3(0.0, 0.0, -8.0)
const LISTEN: String = "Put your ear to the iron"
const HEARD: Array[String] = [
	"Far off, link by link,\nsomething very large is breathing.",
	"The iron hums.\nThe tree hums back, a little lower.",
	"A long groan, and then nothing.\nThe roots have not let go.",
]
const WORDS_SECONDS: float = 7.0
const WORDS_HIGH: float = 2.6
## No mirante, nos eixos do lugar, a partir do meio do tabuado.
const CHEST: Vector3 = Vector3(-2.4, -0.55, 1.2)
const LOOT: Dictionary[StringName, int] = {
	&"chain_iron": 4, &"mana_crystal": 3, &"health_potion": 2
}
const COINS: int = 420
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.3
const LAMP_RANGE: float = 9.5
const FIRE_COLOR: Color = Color(1.0, 0.5, 0.2)
const GLOW_COLOR: Color = Color(1.0, 0.76, 0.45)

var ground: Callable
var tree: HoldfastTree
var water: HoldfastWater
var boats: HoldfastBoats
var folk: HoldfastFolk
var chest: DungeonChest
var ear: DungeonSwitch
var words: Label3D
var houses: Array[Node3D] = []

var _plan: Dictionary = {}
var _lamps: Array[OmniLight3D] = []
var _listener: Node3D
var _heard: int = 0
var _hum: ChainGroan


func _init(world_ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "Holdfast"
	ground = world_ground
	_listener = listener
	position = Vector3(HoldfastGround.TREE.x, HoldfastGround.TOP, HoldfastGround.TREE.y)
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	tree = HoldfastTree.new(MODELS, _plan["tree"]["clumps"])
	add_child(tree)

	for piece in WAYS:
		_raise(piece, Transform3D.IDENTITY)

	for house in HOUSES:
		houses.append(_raise(house[0], _door(house)))

	for yard in YARDS:
		_raise(yard[0], _stood(yard[1], yard[2], deg_to_rad(yard[3])))

	_build_pier()
	_open_hollow()
	_hide_chest()
	water = HoldfastWater.new(
		HoldfastGround.BROOK[-1].z - position.y, HoldfastGround.WATER - position.y
	)
	add_child(water)
	boats = HoldfastBoats.new(MODELS, HoldfastGround.WATER - position.y, listener)
	add_child(boats)
	add_child(LampRow.new(_lamps, day_night))
	add_child(AnchorDressing.new(self, HoldfastDressing.TREES, HoldfastDressing.GOODS))

	if listener != null:
		folk = HoldfastFolk.new(self, _plan["climb"], day_night, listener)
		add_child(folk)
		_hum = ChainGroan.new(HoldfastTree.LINK_MIDDLE, listener, [folk])
		add_child(_hum)
		_keep_stalls.call_deferred()


static func is_on(floor_index: int, clearing: WildsClearing) -> bool:
	return floor_index == 0 and clearing != null and clearing.trails != null


## Um ponto do mapa deste lugar (a leste, ao sul do pé da árvore), no chão do mundo.
func spot(east: float, south: float) -> Vector3:
	var height: float = ground.call(position.x + east, position.z + south)

	return Vector3(east, height - position.y, south)


func _stood(east: float, south: float, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), spot(east, south))


## A porta de uma casa: a frente da peça é +z.
func _door(house: Array) -> Transform3D:
	var way: Vector2 = Vector2.from_angle(-deg_to_rad(house[1]))
	var at: Vector2 = way * float(house[2])
	var front: Vector2 = way if house[3] else -way

	return _stood(at.x, at.y, atan2(front.x, front.y))


## Põe a peça e guarda as lanternas dela; chaminés, fogo e vapor ficam nela.
func _raise(piece: String, where: Transform3D, models: String = MODELS) -> Node3D:
	var built: Node3D = BuiltPiece.raise(models, piece)
	var data: Dictionary = _plan.get(piece, {})

	built.transform = where
	add_child(built)

	for lamp: Array in data.get("lamps", []):
		_lamps.append(BuiltPiece.lamp(where * _mark(lamp), LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE))

	for smoke: Array in data.get("smoke", []) + data.get("steam", []):
		var mouth: Marker3D = Marker3D.new()

		mouth.position = where * _mark(smoke)
		mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
		add_child(mouth)

	for fire: Array in data.get("fires", []):
		add_child(BuiltPiece.lamp(where * _mark(fire), FIRE_COLOR, LAMP_ENERGY, LAMP_RANGE * 0.7))

	return built


static func _mark(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


## Do capim da margem para leste, sobre a água.
func _build_pier() -> void:
	for index in PIER_RUNS:
		var at: float = PIER.x + RUN * (index + 0.5)

		_raise("jetty", _on_deck(at), LAKE_MODELS)

	_raise("jetty_head", _on_deck(PIER.x + RUN * (PIER_RUNS + 0.5)), LAKE_MODELS)


func _on_deck(east: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(east, DECK_LEVEL, PIER.y))


## O oco do tronco: a pedra, as velas e o pedaço de elo que a madeira não cobriu.
func _open_hollow() -> void:
	var where: Transform3D = Transform3D(Basis.IDENTITY, SHRINE)

	_raise("shrine", where)

	for glow: Array in _plan["shrine"]["glow"]:
		add_child(BuiltPiece.lamp(where * _mark(glow), GLOW_COLOR, 1.7, 7.0))

	ear = DungeonSwitch.make(LISTEN, 2.4, 1.6)
	ear.position = LISTEN_AT
	ear.used.connect(_listen)
	add_child(ear)
	words = Label3D.new()
	words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	words.font_size = 46
	words.outline_size = 12
	words.pixel_size = CarvedStone.PIXEL
	words.modulate = CarvedStone.COLOR
	words.position = LISTEN_AT + Vector3.UP * WORDS_HIGH
	words.visible = false
	add_child(words)


## O elo responde a quem encosta o ouvido, e cada vez diz outra coisa.
func _listen() -> void:
	words.text = HEARD[_heard % HEARD.size()]
	words.visible = true
	_heard += 1

	if _hum != null and is_inside_tree():
		_hum.groan()

	get_tree().create_timer(WORDS_SECONDS).timeout.connect(_hush)


func _hush() -> void:
	words.visible = false
	ear.reset()


func _hide_chest() -> void:
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = LOOT
	chest.coins = COINS
	chest.position = _mark(_plan["climb"]["lookout"][0]) + CHEST
	chest.rotation_degrees.y = HoldfastTree.LINK_WAY
	add_child(chest)


func _keep_stalls() -> void:
	var screen: ShopScreen = get_tree().get_first_node_in_group(ShopScreen.GROUP) as ShopScreen

	for index in KEEPERS.size():
		var yard: Array = YARDS[KEEPERS[index][0]]
		var turn: float = deg_to_rad(yard[3])
		var keeper: BeatWalker = WestfoldFolk.new_farmer(KEEPERS[index][2], index * 4 + 1)

		keeper.name = "Keeper%d" % index
		keeper.idle_animation = WalkingNpc.CHAT_ANIMATION
		keeper.transform = _stood(yard[1], yard[2], turn)
		keeper.position -= Vector3(sin(turn), 0.0, cos(turn)) * KEEPER_BACK
		add_child(keeper)

		if screen != null:
			keeper.add_child(ShopCounter.new(KEEPERS[index][1], screen))
