class_name WildsHavenParts
extends RefCounted
## As dez casas da rua de Glasshaven repetidas nos quarteirões da cidade grande: os mesmos modelos
## de art/glasshaven, à parte de WildsPlaceParts.SPECS para caber (WildsPlaceParts.spec_of acha
## aqui). Os números começam em 2000 para não cruzar com as outras peças.
## Cada modelo foi gravado onde a casa fica na rua (HOMES em tools_src/build_glasshaven.py): `at` e
## `turn` são esse lugar, e `home` o traz de volta à origem. O resto é a planta da casa, da mesma
## tabela, com que WildsHavenMass faz a massa de longe.

enum Part {
	GATE_INN = 2000,
	WELL_HOUSE,
	CLOCK_HOUSE,
	WEAVER_HOUSE,
	COTTAGE,
	HILL_HOUSE,
	INN,
	CHANDLER,
	GLASS_SHOP,
	CORNER_HOUSE,
	SHOP_BREAD,
	SHOP_FRUIT,
	SHOP_CLOTH,
	SHOP_FLASK,
	SHOP_SMITH,
	SHOP_BOOKS,
}

const MODEL_PATH: String = "res://art/glasshaven/%s.gltf"
const FAR_SUFFIX: String = "_far"
const PLASTER: Dictionary[StringName, Color] = {
	&"cream": Color("f3e6c8"),
	&"ochre": Color("ecc27a"),
	&"rose": Color("e8b09a"),
	&"sage": Color("cbd6ae"),
	&"sky": Color("bcd0d8"),
	&"white": Color("f4eee0"),
}
const TILES: Dictionary[StringName, Color] = {
	&"clay": Color("c05e45"),
	&"rust": Color("a9523a"),
	&"honey": Color("ce8549"),
	&"teal": Color("508988"),
}
## at: leste, norte, altura na planta da rua; turn: para onde a frente dá (0 sul, 90 leste).
## wide, deep: a casa no chão; stone: altura do térreo de pedra; storeys: a dos andares de cima;
## out: quanto cada um avança sobre a rua; is_gabled: a empena dá para a rua; pitch: subida do
## telhado por metro de vão; hip: parte da ponta do telhado cortada; chimney: x, fundo, altura.
const HOMES: Dictionary[Part, Dictionary] = {
	Part.GATE_INN:
	{
		"at": Vector3(-12.5, 6.8, 0.0),
		"turn": 90.0,
		"wide": 8.6,
		"deep": 7.6,
		"stone": 3.0,
		"storeys": [2.6],
		"out": 0.5,
		"is_gabled": false,
		"pitch": 0.6,
		"hip": 0.45,
		"plaster": &"white",
		"tiles": &"rust",
		"chimney": Vector3(-2.4, 5.2, 4.4),
	},
	Part.WELL_HOUSE:
	{
		"at": Vector3(-14.6, 22.0, 1.7),
		"turn": 90.0,
		"wide": 7.6,
		"deep": 7.6,
		"stone": 2.9,
		"storeys": [2.6, 2.5],
		"out": 0.3,
		"is_gabled": true,
		"pitch": 0.72,
		"hip": 0.0,
		"plaster": &"sage",
		"tiles": &"rust",
		"chimney": Vector3(2.2, 5.6, 4.6),
	},
	Part.CLOCK_HOUSE:
	{
		"at": Vector3(-1.5, 37.4, 6.2),
		"turn": 0.0,
		"wide": 9.0,
		"deep": 7.2,
		"stone": 2.8,
		"storeys": [2.6, 2.5],
		"out": 0.35,
		"is_gabled": false,
		"pitch": 0.66,
		"hip": 0.0,
		"plaster": &"rose",
		"tiles": &"teal",
		"chimney": Vector3(-3.2, 5.0, 4.2),
	},
	Part.WEAVER_HOUSE:
	{
		"at": Vector3(1.6, 48.0, 10.4),
		"turn": 0.0,
		"wide": 7.0,
		"deep": 6.9,
		"stone": 2.7,
		"storeys": [2.6, 2.4],
		"out": 0.45,
		"is_gabled": true,
		"pitch": 0.85,
		"hip": 0.0,
		"plaster": &"cream",
		"tiles": &"clay",
		"chimney": Vector3(-2.1, 4.4, 5.2),
	},
	Part.COTTAGE:
	{
		"at": Vector3(15.2, 45.6, 9.2),
		"turn": 0.0,
		"wide": 6.4,
		"deep": 5.2,
		"stone": 2.6,
		"storeys": [0.9],
		"out": 0.0,
		"is_gabled": false,
		"pitch": 0.95,
		"hip": 0.5,
		"plaster": &"white",
		"tiles": &"honey",
		"chimney": Vector3(2.2, 3.6, 4.4),
	},
	Part.HILL_HOUSE:
	{
		"at": Vector3(-14.8, 48.0, 8.6),
		"turn": 90.0,
		"wide": 7.4,
		"deep": 7.4,
		"stone": 2.8,
		"storeys": [2.6],
		"out": 0.4,
		"is_gabled": true,
		"pitch": 0.8,
		"hip": 0.0,
		"plaster": &"ochre",
		"tiles": &"honey",
		"chimney": Vector3(-2.0, 5.0, 4.8),
	},
	Part.INN:
	{
		"at": Vector3(-17.4, 76.0, 14.0),
		"turn": 90.0,
		"wide": 12.4,
		"deep": 7.4,
		"stone": 3.3,
		"storeys": [2.7, 2.6],
		"out": 0.55,
		"is_gabled": false,
		"pitch": 0.64,
		"hip": 0.0,
		"plaster": &"cream",
		"tiles": &"clay",
		"chimney": Vector3(-4.6, 5.0, 4.6),
	},
	Part.CHANDLER:
	{
		"at": Vector3(-10.6, 88.2, 14.0),
		"turn": 0.0,
		"wide": 7.4,
		"deep": 7.4,
		"stone": 3.0,
		"storeys": [2.6, 2.5],
		"out": 0.5,
		"is_gabled": true,
		"pitch": 0.9,
		"hip": 0.0,
		"plaster": &"sky",
		"tiles": &"teal",
		"chimney": Vector3(2.2, 5.4, 5.6),
	},
	Part.GLASS_SHOP:
	{
		"at": Vector3(-1.0, 88.6, 14.0),
		"turn": 0.0,
		"wide": 9.6,
		"deep": 7.4,
		"stone": 3.2,
		"storeys": [2.7],
		"out": 0.5,
		"is_gabled": false,
		"pitch": 0.75,
		"hip": 0.35,
		"plaster": &"rose",
		"tiles": &"rust",
		"chimney": Vector3(3.4, 5.0, 4.8),
	},
	Part.CORNER_HOUSE:
	{
		"at": Vector3(-6.5, 63.6, 14.0),
		"turn": 180.0,
		"wide": 7.2,
		"deep": 6.8,
		"stone": 2.9,
		"storeys": [2.6, 2.4],
		"out": 0.4,
		"is_gabled": true,
		"pitch": 0.66,
		"hip": 0.0,
		"plaster": &"ochre",
		"tiles": &"clay",
		"chimney": Vector3(-2.2, 5.0, 4.6),
	},
}
## Frentes de loja que se encostam no térreo de uma casa (tools_src/haven_shops.py). A origem é o
## meio do balcão, a parede fica SHOP_BACK atrás.
const SHOPS: Array[Part] = [
	Part.SHOP_BREAD,
	Part.SHOP_FRUIT,
	Part.SHOP_CLOTH,
	Part.SHOP_FLASK,
	Part.SHOP_SMITH,
	Part.SHOP_BOOKS,
]
const SHOP_BACK: float = 0.3
const SHOP_BOX: Vector3 = Vector3(3.0, 2.2, 0.6)
const SHOP_RANGE: float = 130.0
## O lado do térreo sem porta nem lanterna, onde cabe a loja: -1 à esquerda de quem olha a casa.
const SHOP_SIDE: Dictionary[Part, float] = {
	Part.GATE_INN: 1.0,
	Part.WELL_HOUSE: 1.0,
	Part.CLOCK_HOUSE: -1.0,
	Part.WEAVER_HOUSE: 1.0,
	Part.HILL_HOUSE: -1.0,
	Part.INN: -1.0,
	Part.CHANDLER: -1.0,
	Part.GLASS_SHOP: -1.0,
	Part.CORNER_HOUSE: -1.0,
}
## Do canto da casa ao meio da loja.
const SHOP_INSET: float = 1.65

static var _specs: Dictionary[int, Dictionary] = {}
static var _lock: Mutex = Mutex.new()


## Os dados da peça como os de WildsPlaceParts.SPECS. `model` é a malha de longe da rua, `close` a
## de perto.
static func spec_of(part: int) -> Dictionary:
	_lock.lock()

	if not _specs.has(part):
		_specs[part] = _make_spec(part)

	_lock.unlock()

	return _specs[part]


## A altura da beira do telhado.
static func eave_of(part: int) -> float:
	return HOMES[part]["storeys"].reduce(
		func(sum: float, tall: float) -> float: return sum + tall, HOMES[part]["stone"]
	)


static func has(part: int) -> bool:
	return HOMES.has(part) or SHOPS.has(part)


static func _make_spec(part: int) -> Dictionary:
	if SHOPS.has(part):
		return {
			"model": MODEL_PATH % (Part.find_key(part) as String).to_lower(),
			"range": SHOP_RANGE,
			"shadow": true,
			"box": SHOP_BOX,
		}

	var home: Dictionary = HOMES[part]
	var file: String = (Part.find_key(part) as String).to_lower()
	var at: Vector3 = home["at"]
	var placed: Transform3D = Transform3D(
		Basis(Vector3.UP, deg_to_rad(home["turn"])), Vector3(at.x, at.z, -at.y)
	)

	return {
		"model": MODEL_PATH % (file + FAR_SUFFIX),
		"close": MODEL_PATH % file,
		"home": placed.affine_inverse(),
		"size": Vector3(home["wide"], eave_of(part), home["deep"]),
	}
