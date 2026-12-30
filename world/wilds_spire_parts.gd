class_name WildsSpireParts
extends RefCounted
## As peças de Spirewick (tools_src/build_spirewick.py): as casas de reboco claro e telhado de
## ardósia lilás, o muro redondo em lances e torres, o caramanchão de glicínia, a lavanda e as
## bancas de velas e de flores. À parte de WildsPlaceParts.SPECS para caber (WildsPlaceParts.spec_of
## acha aqui); os números começam em 2200 para não cruzar com as outras. A planta de cada casa é a
## mesma de tools_src/spire_homes.py, e dela WildsHavenMass faz a massa de longe. Alcances e caixas
## são números do Claude.

enum Part {
	WICK_CORNER = 2200,
	WICK_TALL,
	WICK_LONG,
	WICK_GARDEN,
	WICK_TWIN,
	WICK_HALL,
	WICK_CORNER_B,
	WICK_TALL_B,
	WICK_LONG_B,
	WICK_GARDEN_B,
	WALL_RUN,
	WALL_RUN_FAR,
	WALL_TOWER,
	WALL_TOWER_FAR,
	PERGOLA,
	PERGOLA_FAR,
	LAVENDER,
	LAVENDER_FAR,
	STALL_CANDLE,
	STALL_FLOWER,
}

const MODEL_PATH: String = "res://art/spirewick/%s.gltf"
const FAR_SUFFIX: String = "_far"
const LIME: Color = Color("ece2ce")
const SLATE: Color = Color("74719a")
## Meia parte da largura e da altura da caixa de um lance de muro.
const WALL_BOX: Vector3 = Vector3(12.1, 7.8, 1.8)
const TOWER_BOX: Vector3 = Vector3(5.6, 10.2, 5.6)
const STALL_BOX: Vector3 = Vector3(3.0, 1.05, 1.05)
## A peça de perto e a de longe, que entra onde a outra sai.
const FAR_OF: Dictionary[Part, Part] = {
	Part.WALL_RUN: Part.WALL_RUN_FAR,
	Part.WALL_TOWER: Part.WALL_TOWER_FAR,
	Part.PERGOLA: Part.PERGOLA_FAR,
	Part.LAVENDER: Part.LAVENDER_FAR,
}
const NEAR_RANGE: Dictionary[Part, float] = {
	Part.WALL_RUN: 60.0,
	Part.WALL_TOWER: 60.0,
	Part.PERGOLA: 50.0,
	Part.LAVENDER: 40.0,
}
const FAR_REACH: Dictionary[Part, float] = {
	Part.WALL_RUN: WildsPlaceParts.WALL_RANGE,
	Part.WALL_TOWER: WildsPlaceParts.WALL_RANGE,
	Part.PERGOLA: 200.0,
	Part.LAVENDER: 260.0,
}
const STALL_RANGE: float = 80.0
## wide, deep: a casa no chão; stone: altura do térreo; storeys: a dos andares; pitch: subida do
## telhado por metro de vão; turret: de que lado fica a torrinha do canto (0 sem).
const HOMES: Dictionary[Part, Dictionary] = {
	Part.WICK_CORNER:
	{
		"wide": 9.0,
		"deep": 8.4,
		"stone": 3.3,
		"storeys": [2.9, 2.6],
		"pitch": 0.75,
		"turret": 1,
		"color": Color("f1dda8"),
		"chimney": Vector3(-3.0, 5.6, 5.4)
	},
	Part.WICK_TALL:
	{
		"wide": 6.6,
		"deep": 7.6,
		"stone": 3.2,
		"storeys": [2.8, 2.6],
		"pitch": 1.05,
		"turret": 0,
		"color": Color("efc9b4"),
		"chimney": Vector3(2.2, 5.6, 5.8)
	},
	Part.WICK_LONG:
	{
		"wide": 11.4,
		"deep": 7.4,
		"stone": 3.3,
		"storeys": [2.8],
		"pitch": 0.68,
		"turret": 0,
		"color": Color("f2eadb"),
		"chimney": Vector3(-4.4, 5.2, 4.6)
	},
	Part.WICK_GARDEN:
	{
		"wide": 7.6,
		"deep": 6.8,
		"stone": 3.0,
		"storeys": [2.5],
		"pitch": 0.8,
		"turret": 0,
		"color": Color("c9dcc4"),
		"chimney": Vector3(-2.4, 4.8, 3.9)
	},
	Part.WICK_TWIN:
	{
		"wide": 9.4,
		"deep": 7.2,
		"stone": 3.2,
		"storeys": [2.7, 2.4],
		"pitch": 0.95,
		"turret": 0,
		"color": Color("cfc3de"),
		"chimney": Vector3(0.0, 5.4, 3.6)
	},
	Part.WICK_HALL:
	{
		"wide": 12.6,
		"deep": 8.6,
		"stone": 3.7,
		"storeys": [3.2, 2.7],
		"pitch": 0.75,
		"turret": -1,
		"color": Color("bfd3df"),
		"chimney": Vector3(4.6, 6.0, 5.8)
	},
	Part.WICK_CORNER_B:
	{
		"wide": 9.0,
		"deep": 8.4,
		"stone": 3.3,
		"storeys": [2.9, 2.6],
		"pitch": 0.75,
		"turret": -1,
		"color": Color("cfc3de"),
		"chimney": Vector3(3.0, 5.6, 5.4)
	},
	Part.WICK_TALL_B:
	{
		"wide": 6.6,
		"deep": 7.6,
		"stone": 3.2,
		"storeys": [2.8, 2.6],
		"pitch": 1.05,
		"turret": 0,
		"color": Color("bfd3df"),
		"chimney": Vector3(2.2, 5.6, 5.8)
	},
	Part.WICK_LONG_B:
	{
		"wide": 11.4,
		"deep": 7.4,
		"stone": 3.3,
		"storeys": [2.8],
		"pitch": 0.68,
		"turret": 0,
		"color": Color("f1dda8"),
		"chimney": Vector3(-4.4, 5.2, 4.6)
	},
	Part.WICK_GARDEN_B:
	{
		"wide": 7.6,
		"deep": 6.8,
		"stone": 3.0,
		"storeys": [2.5],
		"pitch": 0.8,
		"turret": 0,
		"color": Color("efc9b4"),
		"chimney": Vector3(-2.4, 4.8, 3.9)
	},
}
## Onde fica a porta na fachada, em partes da largura: o banco e os vasos vão para o outro lado.
const DOORS: Dictionary[Part, float] = {
	Part.WICK_CORNER: 0.3,
	Part.WICK_TALL: 0.27,
	Part.WICK_LONG: 0.5,
	Part.WICK_GARDEN: 0.68,
	Part.WICK_TWIN: 0.5,
	Part.WICK_HALL: 0.56,
	Part.WICK_CORNER_B: 0.7,
	Part.WICK_TALL_B: 0.73,
	Part.WICK_LONG_B: 0.5,
	Part.WICK_GARDEN_B: 0.3,
}

static var _specs: Dictionary[int, Dictionary] = {}
static var _lock: Mutex = Mutex.new()


static func has(part: int) -> bool:
	return part >= Part.WICK_CORNER and part <= Part.STALL_FLOWER


## Os dados da peça como os de WildsPlaceParts.SPECS.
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


## O que WildsHavenMass precisa saber da casa: a cumeeira corre ao longo da rua e os quatro lados
## do telhado descem até o beiral.
static func mass_of(part: int) -> Dictionary:
	var home: Dictionary = HOMES[part].duplicate()

	home["out"] = 0.0
	home["is_gabled"] = false
	home["hip"] = 1.0
	home["tile_color"] = SLATE
	home["stone_color"] = LIME
	home["band_color"] = LIME

	return home


static func _make_spec(part: int) -> Dictionary:
	var file: String = MODEL_PATH % (Part.find_key(part) as String).to_lower()
	var near: Variant = FAR_OF.find_key(part)

	if HOMES.has(part):
		return {
			"model": MODEL_PATH % ((Part.find_key(part) as String).to_lower() + FAR_SUFFIX),
			"close": file,
			"home": Transform3D.IDENTITY,
			"size": Vector3(HOMES[part]["wide"], eave_of(part), HOMES[part]["deep"]),
		}

	if near != null:
		return {"model": file, "range": FAR_REACH[near], "near": NEAR_RANGE[near], "shadow": true}

	var spec: Dictionary = {
		"model": file, "range": NEAR_RANGE.get(part, STALL_RANGE), "shadow": part != Part.LAVENDER
	}

	match part:
		Part.WALL_RUN:
			spec["box"] = WALL_BOX
		Part.WALL_TOWER:
			spec["box"] = TOWER_BOX
		Part.STALL_CANDLE, Part.STALL_FLOWER:
			spec["box"] = STALL_BOX

	return spec
