class_name WildsAlleyParts
extends RefCounted
## O que enche as ruas de trás de Glasshaven: peças de encostar na parede, de atravessar beco e rua
## e as oficinas, hortas e varais dos quintais (tools_src/haven_alleys.py, haven_crafts.py e
## haven_yards.py). Uma malha e um material cada, por isso um MultiMesh por peça e pedaço. Os
## números começam em 2100 para não cruzar com as outras peças (WildsPlaceParts.spec_of acha aqui).
## A frente é +Z; a peça de parede tem a parede em z = 0. Alcances e caixas são números do Claude.

enum Part {
	WALL_LOGS = 2100,
	WALL_RAIN,
	WALL_CASKS,
	WALL_POTS,
	WALL_HERBS,
	WALL_SACKS,
	WALL_TOOLS,
	WALL_BENCH,
	WALL_WASH,
	WALL_CART,
	WALL_JUNK,
	BACK_DOOR,
	BACK_DOOR_RED,
	ALLEY_LAMP,
	ALLEY_ARCH,
	ALLEY_LINE,
	STREET_LINE,
	STREET_LINE_SMALL,
	YARD_COOPER,
	YARD_STAVES,
	YARD_KILN,
	YARD_POTTER,
	YARD_VATS,
	YARD_CLOTHS,
	YARD_CART,
	YARD_WHEELS,
	YARD_MASON,
	YARD_SAW,
	YARD_COPPER,
	YARD_LINES,
	YARD_BEDS,
	YARD_BEANS,
	YARD_SKEPS,
	YARD_COOP,
	YARD_PERGOLA,
	YARD_WELL,
	YARD_SHED,
	YARD_FENCE,
	YARD_HANDCART,
	YARD_TREE,
	YARD_APPLE,
	YARD_TREE_FAR,
	YARD_APPLE_FAR,
}

const MODEL_PATH: String = "res://art/glasshaven/%s.gltf"
const WALL_RANGE: float = 48.0
const YARD_RANGE: float = 60.0
## O que passa por cima da rua se vê do fim dela.
const HIGH_RANGE: float = 90.0
## Até aqui a árvore tem todas as folhas; depois vale a rala.
const TREE_RANGE: float = 42.0
const FAR_TREES: Dictionary[Part, Part] = {
	Part.YARD_TREE: Part.YARD_TREE_FAR,
	Part.YARD_APPLE: Part.YARD_APPLE_FAR,
}
## A caixa em que o herói esbarra: [tamanho, meio dela no chão (z)]. Sem caixa: o que está acima da
## cabeça, o que é baixo ou mole demais para parar alguém.
const BOXES: Dictionary[Part, Array] = {
	Part.WALL_LOGS: [Vector3(2.6, 1.9, 0.75), 0.38],
	Part.WALL_RAIN: [Vector3(0.8, 1.1, 0.7), 0.36],
	Part.WALL_CASKS: [Vector3(2.0, 1.7, 0.8), 0.42],
	Part.WALL_POTS: [Vector3(2.0, 1.3, 0.6), 0.32],
	Part.WALL_HERBS: [Vector3(1.6, 0.9, 0.5), 0.3],
	Part.WALL_SACKS: [Vector3(1.8, 0.7, 0.7), 0.4],
	Part.WALL_TOOLS: [Vector3(2.4, 1.0, 0.5), 0.26],
	Part.WALL_BENCH: [Vector3(1.8, 0.45, 0.42), 0.26],
	Part.WALL_WASH: [Vector3(2.2, 0.8, 0.6), 0.4],
	Part.WALL_CART: [Vector3(1.6, 1.0, 1.0), 0.6],
	Part.WALL_JUNK: [Vector3(2.0, 1.0, 0.6), 0.34],
	Part.BACK_DOOR: [Vector3(1.4, 0.18, 0.7), 0.36],
	Part.BACK_DOOR_RED: [Vector3(1.4, 0.18, 0.7), 0.36],
	Part.YARD_COOPER: [Vector3(2.6, 0.9, 1.2), 0.0],
	Part.YARD_STAVES: [Vector3(2.0, 1.5, 1.6), 0.2],
	Part.YARD_KILN: [Vector3(2.6, 2.2, 2.2), 0.0],
	Part.YARD_POTTER: [Vector3(2.8, 0.9, 1.0), 0.1],
	Part.YARD_VATS: [Vector3(3.8, 1.1, 1.3), 0.0],
	Part.YARD_CART: [Vector3(2.4, 1.2, 1.6), 0.1],
	Part.YARD_WHEELS: [Vector3(2.4, 0.9, 1.2), 0.0],
	Part.YARD_MASON: [Vector3(2.2, 1.1, 1.2), 0.0],
	Part.YARD_SAW: [Vector3(2.6, 0.9, 0.9), 0.0],
	Part.YARD_COPPER: [Vector3(1.6, 1.1, 1.2), -0.2],
	Part.YARD_BEDS: [Vector3(4.2, 0.24, 2.2), 0.0],
	Part.YARD_BEANS: [Vector3(3.6, 1.2, 1.6), 0.0],
	Part.YARD_SKEPS: [Vector3(2.4, 1.3, 0.6), 0.0],
	Part.YARD_COOP: [Vector3(1.8, 1.7, 1.2), 0.0],
	Part.YARD_PERGOLA: [Vector3(2.4, 0.8, 0.8), 0.0],
	Part.YARD_WELL: [Vector3(1.8, 1.0, 1.8), 0.0],
	Part.YARD_SHED: [Vector3(4.2, 2.6, 0.9), 0.5],
	Part.YARD_FENCE: [Vector3(3.0, 0.9, 0.16), 0.0],
	Part.YARD_TREE: [Vector3(0.6, 3.0, 0.6), 0.0],
	Part.YARD_APPLE: [Vector3(0.4, 1.6, 0.4), 0.0],
	Part.YARD_HANDCART: [Vector3(1.1, 1.0, 1.4), 0.1],
}

## O que brilha na peça: lanterna, ou o fogo das de FIRES (à direita, altura, à frente).
const GLOWS: Dictionary[Part, Vector3] = {
	Part.BACK_DOOR: Vector3(-0.42, 2.08, 0.72),
	Part.BACK_DOOR_RED: Vector3(-0.42, 2.08, 0.72),
	Part.ALLEY_LAMP: Vector3(0.0, 2.34, 0.52),
	Part.ALLEY_ARCH: Vector3(0.0, 2.64, 0.0),
	Part.YARD_PERGOLA: Vector3(0.0, 2.1, 0.0),
	Part.YARD_KILN: Vector3(0.0, 0.7, 1.6),
	Part.YARD_COOPER: Vector3(0.0, 0.8, 0.0),
	Part.YARD_VATS: Vector3(0.0, 0.5, 0.9),
	Part.YARD_COPPER: Vector3(0.0, 0.4, 0.7),
}
## A energia de golpe que cada coisa solta aguenta antes de cair em pedaços (WildsCampBreakables); o
## que não está aqui é da casa ou da oficina e fica.
const HOLDS: Dictionary[Part, float] = {
	Part.WALL_POTS: 40.0,
	Part.WALL_SACKS: 40.0,
	Part.WALL_HERBS: 40.0,
	Part.YARD_CLOTHS: 40.0,
	Part.YARD_LINES: 40.0,
	Part.YARD_SKEPS: 40.0,
	Part.WALL_CASKS: 60.0,
	Part.WALL_RAIN: 60.0,
	Part.WALL_JUNK: 60.0,
	Part.WALL_TOOLS: 60.0,
	Part.WALL_WASH: 60.0,
	Part.YARD_STAVES: 60.0,
	Part.YARD_FENCE: 60.0,
	Part.WALL_LOGS: 90.0,
	Part.WALL_CART: 90.0,
	Part.YARD_HANDCART: 90.0,
}
const FIRES: Array[Part] = [Part.YARD_KILN, Part.YARD_COOPER, Part.YARD_VATS, Part.YARD_COPPER]

static var _specs: Dictionary[int, Dictionary] = {}
static var _lock: Mutex = Mutex.new()


static func has(part: int) -> bool:
	return part >= Part.WALL_LOGS and part <= Part.YARD_APPLE_FAR


static func has_fire(part: int) -> bool:
	return FIRES.has(part)


## Os dados da peça como os de WildsPlaceParts.SPECS.
static func spec_of(part: int) -> Dictionary:
	_lock.lock()

	if not _specs.has(part):
		_specs[part] = _make_spec(part)

	_lock.unlock()

	return _specs[part]


static func _make_spec(part: int) -> Dictionary:
	var spec: Dictionary = {
		"model": MODEL_PATH % (Part.find_key(part) as String).to_lower(),
		"range": _range_of(part),
		"shadow": true,
	}

	if BOXES.has(part):
		spec["box"] = BOXES[part][0]
		spec["box_ahead"] = BOXES[part][1]

	if FAR_TREES.has(part):
		spec["far"] = FAR_TREES[part]
	elif FAR_TREES.find_key(part) != null:
		spec["near"] = TREE_RANGE

	return spec


static func _range_of(part: int) -> float:
	if part >= Part.ALLEY_ARCH and part <= Part.STREET_LINE_SMALL:
		return HIGH_RANGE

	if part >= Part.YARD_TREE:
		return TREE_RANGE if FAR_TREES.has(part) else WildsPlaceParts.FAR_RANGE

	return YARD_RANGE if part >= Part.YARD_COOPER else WALL_RANGE
