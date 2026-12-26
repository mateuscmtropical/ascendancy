class_name FarmBelts
extends RefCounted
## A lavoura em volta das cidades, vilas e postos do andar 1: talhões numa grade girada e um pouco
## torta, cada um com a sua cultura, sebes e renques de árvores entre eles, pasto cercado e os
## terreiros (WaysidePlan os monta). Sem isso toda muralha dava num gramado vazio; só a vila inicial
## (TownOutskirts) e Westfold tinham roça. Que talhão existe e o que se planta sai de
## tools_src/plan_farms.gd, sobre o relevo de verdade; aqui se lê, de qualquer thread. Referência: a
## colcha de talhões e sebes de The Witcher 3 (Velen, White Orchard). Traçado e números do Claude.

## Continua WestfoldSite.Crop, com que divide o trigo (WheatTufts).
enum Crop {
	WHEAT,
	PALE,
	BARLEY,
	STUBBLE,
	FLAX,
	LAVENDER,
	POPPY,
	PASTURE,
	ORCHARD,
	GREENS,
	YARD,
	## Queimado: em volta do forte dos bandidos.
	BURNT,
}
enum Edge { NOTHING, HEDGE, TREES }

const PATH: String = "res://world/floors/floor1_farms.json"
const SQUARE: float = 128.0
## A malha em que o chão bruto (WildsLedges) se afasta da lavoura: some nela e volta numa casa.
const TAMED: float = 32.0
const PATH_HALF: float = 1.5
const WARP: Vector2 = Vector2(6.0, 4.5)
const WAVE: Vector2 = Vector2(0.031, 0.027)
const COLORS: Dictionary[Crop, Color] = {
	Crop.WHEAT: Color(0.86, 0.66, 0.24),
	Crop.PALE: Color(0.93, 0.78, 0.42),
	Crop.BARLEY: Color(0.68, 0.7, 0.27),
	Crop.STUBBLE: Color(0.8, 0.66, 0.38),
	Crop.FLAX: Color(0.35, 0.48, 0.85),
	Crop.LAVENDER: Color(0.5, 0.44, 0.68),
	Crop.POPPY: Color(0.62, 0.38, 0.23),
	Crop.GREENS: Color(0.45, 0.43, 0.22),
	Crop.BURNT: Color(0.24, 0.2, 0.17),
}
## O código de flor da relva (WildsFlowerFields) de cada campo florido.
const BLOOMS: Dictionary[Crop, float] = {Crop.FLAX: 0.5, Crop.LAVENDER: 0.75, Crop.POPPY: 1.0}
## Aqui a relva que sobra tem a cor do chão: palha cortada, cinza.
const STRAW: Array[Crop] = [Crop.STUBBLE, Crop.BURNT]
const STRAW_HEIGHT: float = 0.42
## Parte dos tufos do talhão que dá flor.
const BLOOM_SHARE: Dictionary[Crop, float] = {
	Crop.FLAX: 0.72, Crop.LAVENDER: 0.85, Crop.POPPY: 0.42
}
## Quanto a relva de verdade some na horta e no talhão queimado (o alfa do chão).
const BARE: Dictionary[Crop, float] = {Crop.GREENS: 0.6, Crop.BURNT: 0.28}
## Entre dois talhões: até este sorteio, sebe; até este, renque de árvores; o resto é passagem.
const HEDGE_SHARE: float = 0.36
const TREES_SHARE: float = 0.5
const HEDGE_STEP: float = 1.7
const TREES_STEP: float = 9.0
const HEDGE_SIZE: Vector2 = Vector2(0.75, 1.15)
## Na sebe, uma árvore a cada tantas moitas.
const HEDGE_TREE_EVERY: int = 17
const HEDGE_TREE_AT: int = 8
const HEDGE_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.FLOWER_BUSH,
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.BERRY_BUSH,
]
const ORCHARD_STEP: float = 8.0
const FRUIT: Array[WildsFlora.Kind] = [WildsFlora.Kind.APPLE_TREE, WildsFlora.Kind.ORANGE_TREE]
const GREENS_STEP: Vector2 = Vector2(2.4, 3.2)
const RICKS: Array[Vector2] = [
	Vector2(0.24, 0.3), Vector2(0.7, 0.22), Vector2(0.5, 0.62), Vector2(0.82, 0.76)
]
## Da beira do talhão para dentro: a primeira árvore e a primeira fileira.
const ORCHARD_IN: float = 5.0
const GREENS_IN: float = 3.4
## Folga da pista para planta e cerca.
const OFF_ROAD: float = 2.2


class Belt:
	extends RefCounted

	var name: String
	var at: Vector2
	var turn: float
	var plot: Vector2
	var fence: StringName
	var number: int
	var fruit: int
	var cells: Dictionary[Vector2i, int] = {}
	var bounds: Rect2 = Rect2()

	func to_grid(spot: Vector2) -> Vector2:
		var turned: Vector2 = (spot - at).rotated(-turn)

		return turned + Vector2(sin(turned.y * WAVE.x), sin(turned.x * WAVE.y)) * WARP

	## O inverso de to_grid, em poucas voltas (o torto é pequeno).
	func from_grid(grid: Vector2) -> Vector2:
		var turned: Vector2 = grid

		for _step in 4:
			turned = grid - Vector2(sin(turned.y * WAVE.x), sin(turned.x * WAVE.y)) * WARP

		return turned.rotated(turn) + at

	## Um ponto do talhão: share 0 a 1 de lado a lado.
	func in_cell(cell: Vector2i, share: Vector2) -> Vector2:
		return from_grid((Vector2(cell) + share) * plot)


static var _belts: Array[Belt] = _read()
static var _by_square: Dictionary[Vector2i, Belt] = _sorted(_belts)
static var _tamed: Dictionary[Vector2i, bool] = _find_tamed(_belts)


static func belts() -> Array[Belt]:
	return _belts


## A roça que alcança o ponto; null fora de todas.
static func belt_at(x: float, z: float) -> Belt:
	return _by_square.get(Vector2i(floori(x / SQUARE), floori(z / SQUARE)))


static func is_near(area: Rect2) -> bool:
	return _belts.any(func(belt: Belt) -> bool: return belt.bounds.intersects(area))


## Metros para dentro do talhão em que o ponto está (negativo: passagem ou fora da lavoura) e a
## cultura dele (Crop).
static func plot_at(x: float, z: float) -> Vector2:
	var belt: Belt = belt_at(x, z)
	var grid: Vector2
	var cell: Vector2i
	var within: Vector2
	var inside: float

	if belt == null:
		return Vector2(-1.0, Crop.YARD)

	grid = belt.to_grid(Vector2(x, z))
	cell = Vector2i((grid / belt.plot).floor())

	if not belt.cells.has(cell):
		return Vector2(-1.0, Crop.YARD)

	within = grid - Vector2(cell) * belt.plot

	inside = minf(minf(within.x, belt.plot.x - within.x), minf(within.y, belt.plot.y - within.y))

	return Vector2(minf(inside - PATH_HALF, WaysidePlan.find_gap(x, z)), belt.cells[cell])


## Ali não nasce árvore, moita nem pedra do mundo: em talhão nenhum nem na passagem entre eles.
static func is_kept(x: float, z: float, margin: float) -> bool:
	var belt: Belt = belt_at(x, z)
	var grid: Vector2

	if belt == null:
		return false

	grid = belt.to_grid(Vector2(x, z))

	for corner in 4 if margin > 0.0 else 1:
		@warning_ignore("integer_division")
		var away: Vector2 = Vector2(corner % 2 * 2 - 1, corner / 2 * 2 - 1) * margin

		if belt.cells.has(Vector2i(((grid + away) / belt.plot).floor())):
			return true

	return false


## 0 na lavoura e na passagem, 1 a uma casa de TAMED dali: ninguém ara em cima de um degrau.
static func off_share(x: float, z: float) -> float:
	var spot: Vector2 = Vector2(x, z) / TAMED
	var node: Vector2i = Vector2i(spot.floor())
	var along: Vector2 = spot - Vector2(node)

	return lerpf(
		lerpf(_wild(node), _wild(node + Vector2i.RIGHT), along.x),
		lerpf(_wild(node + Vector2i.DOWN), _wild(node + Vector2i.ONE), along.x),
		along.y
	)


## A cor do chão com a lavoura: de longe, sem as plantas, é ela que se vê.
static func painted(x: float, z: float, natural: Color) -> Color:
	var plot: Vector2 = plot_at(x, z)
	var crop: Crop = int(plot.y) as Crop

	if not COLORS.has(crop):
		return natural

	var share: float = smoothstep(-0.6, 1.2, plot.x)
	var color: Color = natural.lerp(COLORS[crop], share)

	# A clareira de terra batida do campo some ali: nela a cor da flor ficava lisa, sem planta.
	color.a = lerpf(natural.a, float(BARE.get(crop, 0.0)), share)

	return color


## A cor do chão ali é a da flor ou a da horta, não a da relva que nasce nela (WildsRoadside).
static func is_dyed(x: float, z: float) -> bool:
	var plot: Vector2 = plot_at(x, z)

	return plot.x > -1.0 and COLORS.has(int(plot.y)) and not int(plot.y) in STRAW


## Ali se cortou ou queimou: a relva que resta tem a cor do chão, e não a do campo.
static func is_straw(x: float, z: float) -> bool:
	var plot: Vector2 = plot_at(x, z)

	# A clareira de um achado também: um canto nela esverdeava 16 m de restolho.
	return int(plot.y) in STRAW and (plot.x > 0.0 or WaysidePlan.find_gap(x, z) < 0.0)


## O código da flor do tufo no talhão florido, para o sorteio dele; 0 sem flor.
static func bloom_of(crop: Crop, draw: float) -> float:
	return BLOOMS[crop] if BLOOMS.has(crop) and draw < BLOOM_SHARE[crop] else 0.0


## Põe no pedaço as sebes, os renques, o pomar, a horta e as medas que caem nele. Roda na thread
## que monta o pedaço.
static func fill(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var area: Rect2 = chunk.area()

	for belt in _belts:
		if not belt.bounds.intersects(area):
			continue

		var place: WildsPlace = WildsPlace.new()

		place.center = belt.at

		var sink: WildsPlaceSink = WildsPlaceSink.new(place, chunk, terrain)
		var reach: float = belt.plot.length() * 0.5 + 8.0

		for cell in belt.cells:
			if area.grow(reach).has_point(belt.in_cell(cell, Vector2.ONE * 0.5)):
				_plant_edges(belt, cell, sink)
				_plant_inside(belt, cell, sink)


## O que há na linha entre o talhão e o vizinho do oeste (is_across) ou do norte.
static func edge_of(belt: Belt, cell: Vector2i, is_across: bool) -> Edge:
	var other: Vector2i = cell - (Vector2i.RIGHT if is_across else Vector2i.DOWN)
	var draw: float = _draw(Vector3i(cell.x, cell.y, belt.number * 2 + int(is_across)))
	var plain: Array[int] = [Crop.PASTURE, Crop.YARD]

	for side: Vector2i in [cell, other]:
		if belt.cells.get(side, Crop.WHEAT) in plain:
			return Edge.NOTHING

	if draw < HEDGE_SHARE:
		return Edge.HEDGE

	return Edge.TREES if draw < TREES_SHARE else Edge.NOTHING


static func _plant_edges(belt: Belt, cell: Vector2i, sink: WildsPlaceSink) -> void:
	for side in 4:
		# O lado leste e o sul são do vizinho, se ele existe.
		var is_across: bool = side % 2 == 0
		var owner: Vector2i = cell

		if side >= 2:
			owner += Vector2i.RIGHT if is_across else Vector2i.DOWN

			if belt.cells.has(owner):
				continue

		var kind: Edge = edge_of(belt, owner, is_across)

		if kind == Edge.NOTHING:
			continue

		var from: Vector2 = Vector2(owner) * belt.plot
		var along: Vector2 = Vector2.DOWN if is_across else Vector2.RIGHT
		var length: float = belt.plot.y if is_across else belt.plot.x
		var step: float = HEDGE_STEP if kind == Edge.HEDGE else TREES_STEP

		for index in int(length / step):
			_plant_on_edge(belt.from_grid(from + along * (index + 0.5) * step), index, kind, sink)


static func _plant_on_edge(spot: Vector2, index: int, kind: Edge, sink: WildsPlaceSink) -> void:
	if not sink.area.has_point(spot):
		return

	var random: RandomNumberGenerator = sink.random_at(spot)
	var size: float = random.randf_range(HEDGE_SIZE.x, HEDGE_SIZE.y)
	var plant: WildsFlora.Kind = HEDGE_KINDS[random.randi() % HEDGE_KINDS.size()]

	spot += Vector2(random.randf() - 0.5, random.randf() - 0.5) * 0.7

	if kind == Edge.TREES:
		plant = WildsFlora.Kind.BROADLEAF_SLIM
	elif index % HEDGE_TREE_EVERY == HEDGE_TREE_AT:
		plant = WildsFlora.Kind.BROADLEAF_ROUND

	_plant(plant, spot, size, sink)


static func _plant(kind: WildsFlora.Kind, spot: Vector2, size: float, sink: WildsPlaceSink) -> void:
	if sink.area.has_point(spot) and not _is_on_road(spot, sink.terrain):
		sink.plant([kind, spot, size])


static func _plant_inside(belt: Belt, cell: Vector2i, sink: WildsPlaceSink) -> void:
	match belt.cells[cell]:
		Crop.ORCHARD:
			for spot in _rows(belt, cell, ORCHARD_IN, Vector2.ONE * ORCHARD_STEP):
				var size: float = 0.9 + 0.25 * _draw(Vector3i(int(spot.x), int(spot.y), 3))

				_plant(FRUIT[belt.fruit], spot, size, sink)
		Crop.GREENS:
			var yaw: float = -belt.turn

			for spot in _rows(belt, cell, GREENS_IN, GREENS_STEP):
				_put(WildsPlaceParts.Part.CROP_ROW, spot, yaw, GREENS_STEP.x, sink)
		Crop.STUBBLE:
			for share in RICKS:
				var spot: Vector2 = belt.in_cell(cell, share)

				if not WaysidePlan.is_kept(spot.x, spot.y, 2.0):
					_put(WildsPlaceParts.Part.HAYSTACK, spot, spot.x + spot.y, 1.0, sink)


static func _put(
	part: WildsPlaceParts.Part, spot: Vector2, yaw: float, stretch: float, sink: WildsPlaceSink
) -> void:
	if sink.area.has_point(spot) and not _is_on_road(spot, sink.terrain):
		sink.put_planned([part, spot, yaw, Vector3(stretch, 1.0, 1.0), 0.0])


static func _is_on_road(spot: Vector2, terrain: WildsTerrain) -> bool:
	return terrain.clearing.is_road(spot.x, spot.y, OFF_ROAD)


static func _rows(belt: Belt, cell: Vector2i, inset: float, step: Vector2) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	var room: Vector2 = belt.plot - Vector2.ONE * inset * 2.0
	var count: Vector2i = Vector2i((room / step).floor())
	var left: Vector2 = (room - Vector2(count) * step) * 0.5

	for index in count.x * count.y:
		@warning_ignore("integer_division")
		var at: Vector2 = Vector2(index % count.x + 0.5, index / count.x + 0.5) * step

		found.append(belt.from_grid(Vector2(cell) * belt.plot + Vector2.ONE * inset + left + at))

	return found


static func _draw(key: Vector3i) -> float:
	return posmod(hash(key), 1000) / 1000.0


static func _read() -> Array[Belt]:
	var found: Array[Belt] = []

	if not FileAccess.file_exists(PATH):
		return found

	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(PATH))["belts"]:
		var belt: Belt = make(entry, found.size())

		for cell: Array in entry["cells"]:
			var here: Vector2i = Vector2i(cell[0], cell[1])

			belt.cells[here] = int(cell[2])

			for corner in 4:
				@warning_ignore("integer_division")
				var spot: Vector2 = belt.in_cell(here, Vector2(corner % 2, corner / 2))

				if belt.bounds.has_area():
					belt.bounds = belt.bounds.expand(spot)
				else:
					belt.bounds = Rect2(spot, Vector2.ONE)

		belt.bounds = belt.bounds.grow(WARP.length())
		found.append(belt)

	return found


## A roça vazia da entrada (o planejador põe os talhões).
static func make(entry: Dictionary, number: int) -> Belt:
	var belt: Belt = Belt.new()

	belt.name = entry["name"]
	belt.at = Vector2(entry["at"][0], entry["at"][1])
	belt.turn = entry["turn"]
	belt.plot = Vector2(entry["plot"][0], entry["plot"][1])
	belt.fence = StringName(entry["fence"] as String)
	belt.fruit = int(entry["fruit"])
	belt.number = number

	return belt


static func _sorted(all: Array[Belt]) -> Dictionary[Vector2i, Belt]:
	var found: Dictionary[Vector2i, Belt] = {}

	for belt in all:
		var first: Vector2i = Vector2i((belt.bounds.position / SQUARE).floor())
		var last: Vector2i = Vector2i((belt.bounds.end / SQUARE).floor())

		for x in range(first.x, last.x + 1):
			for z in range(first.y, last.y + 1):
				found[Vector2i(x, z)] = belt

	return found


static func _wild(node: Vector2i) -> float:
	return 0.0 if _tamed.has(node) else 1.0


## Os nós da malha TAMED em volta de cada talhão.
static func _find_tamed(all: Array[Belt]) -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {}

	for belt in all:
		for cell in belt.cells:
			for step in 25:
				@warning_ignore("integer_division")
				var share: Vector2 = Vector2(step % 5, step / 5) / 4.0
				var node: Vector2i = Vector2i((belt.in_cell(cell, share) / TAMED).floor())

				for corner: Vector2i in [
					Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE
				]:
					found[node + corner] = true

	return found
