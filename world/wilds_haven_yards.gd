class_name WildsHavenYards
extends RefCounted
## O miolo dos quarteirões de Glasshaven, atrás das casas: cada um é de um ofício (tanoeiro, oleiro,
## tintureiro, segeiro, canteiro, lavadeiras, taverna) ou da comida da casa (horta, abelhas,
## galinhas). No meio fica o poço ou a árvore com bancos, no chão pisado; dos becos vem a trilha
## até ele; em volta, as oficinas, as hortas e os varais, virados para o meio, e pomar no que
## sobra. Quarteirões vizinhos nunca têm o mesmo ofício. Medidas e listas: números do Claude.

enum Trade { COOPER, POTTER, DYER, WHEELWRIGHT, MASON, LAUNDRY, TAVERN, GARDEN, BEES, HENS }

const SALT: int = 5531
## Do fundo da casa mais funda ao quintal.
const CLEAR_OF_HOUSES: float = 1.2
const COLUMNS: int = 3
const MIDDLE: Vector2i = Vector2i.ONE
## O chão pisado do meio: quase o quintal todo onde se trabalha, menos onde há horta.
const WORK_YARD_TREAD: float = 9.5
const HOME_YARD_TREAD: float = 6.8
const WORK_TREAD: float = 3.0
## Do meio de um canto à trilha: menos que isso, ele fica vazio.
const OFF_PATH: float = 3.0
const BENCH_OUT: float = 1.9
## Quintal menor que isso leva só pomar.
const LEAST_YARD: float = 15.0
## O que há em cada canto de um ofício: [peça, metros para o lado, metros para o meio, giro].
const WORK: Dictionary[Trade, Array] = {
	Trade.COOPER:
	[
		[[WildsAlleyParts.Part.YARD_COOPER, 0.0, 0.4, 0.0]],
		[
			[WildsAlleyParts.Part.YARD_STAVES, -0.8, 0.0, 0.0],
			[WildsAlleyParts.Part.YARD_HANDCART, 2.0, 0.6, 0.5],
		],
	],
	Trade.POTTER:
	[
		[[WildsAlleyParts.Part.YARD_KILN, 0.0, -0.4, 0.0]],
		[[WildsAlleyParts.Part.YARD_POTTER, -0.3, 0.3, 0.0]],
	],
	Trade.DYER:
	[
		[[WildsAlleyParts.Part.YARD_VATS, 0.0, 0.3, 0.0]],
		[
			[WildsAlleyParts.Part.YARD_CLOTHS, 0.0, 1.3, 0.06],
			[WildsAlleyParts.Part.YARD_CLOTHS, 0.4, -1.3, -0.08],
		],
	],
	Trade.WHEELWRIGHT:
	[
		[[WildsAlleyParts.Part.YARD_CART, -0.3, 0.2, 0.0]],
		[[WildsAlleyParts.Part.YARD_WHEELS, -0.3, 0.3, 0.0]],
	],
	Trade.MASON:
	[
		[[WildsAlleyParts.Part.YARD_MASON, 0.0, 0.2, 0.0]],
		[[WildsAlleyParts.Part.YARD_SAW, -0.4, 0.2, 0.0]],
	],
	Trade.LAUNDRY:
	[
		[[WildsAlleyParts.Part.YARD_COPPER, 0.0, 0.6, 0.0]],
		[
			[WildsAlleyParts.Part.YARD_LINES, 0.0, 1.4, 0.05],
			[WildsAlleyParts.Part.YARD_LINES, 0.3, -1.9, -0.04],
		],
	],
	Trade.TAVERN:
	[
		[[WildsAlleyParts.Part.YARD_PERGOLA, 0.0, 0.0, 0.0]],
		[[WildsAlleyParts.Part.YARD_PERGOLA, 0.0, 0.0, 0.0]],
	],
	Trade.GARDEN:
	[
		[
			[WildsAlleyParts.Part.YARD_BEDS, 0.0, 1.4, 0.0],
			[WildsAlleyParts.Part.YARD_BEDS, 0.2, -1.8, PI],
		],
		[[WildsAlleyParts.Part.YARD_BEANS, 0.0, 0.0, 0.0]],
	],
	Trade.BEES:
	[
		[
			[WildsAlleyParts.Part.YARD_SKEPS, 0.0, -0.6, 0.0],
			[WildsPlaceParts.Part.FLOWER_BED, -2.2, 1.2, 0.3],
			[WildsPlaceParts.Part.FLOWER_BED, 2.2, 1.0, -0.4],
		],
		[
			[WildsAlleyParts.Part.YARD_SKEPS, 0.0, -0.8, 0.0],
			[WildsPlaceParts.Part.FLOWER_BED, 0.0, 1.4, 0.0],
		],
	],
	Trade.HENS:
	[
		[
			[WildsAlleyParts.Part.YARD_COOP, 0.0, -1.0, 0.0],
			[WildsAlleyParts.Part.YARD_FENCE, -3.1, -0.6, PI * 0.5],
			[WildsAlleyParts.Part.YARD_FENCE, 3.1, -0.6, -PI * 0.5],
			[WildsAlleyParts.Part.YARD_FENCE, -1.9, 1.7, 0.0],
		],
		[[WildsAlleyParts.Part.YARD_BEDS, 0.0, 0.0, 0.0]],
	],
}
## O que qualquer quintal tem além do ofício.
const HOMELY: Array[Array] = [
	[[WildsAlleyParts.Part.YARD_LINES, 0.0, 0.0, 0.1]],
	[[WildsAlleyParts.Part.YARD_BEDS, 0.0, 0.0, 0.0]],
	[[WildsAlleyParts.Part.YARD_BEANS, 0.0, 0.0, 0.0]],
	[
		[WildsAlleyParts.Part.YARD_COPPER, -1.0, 0.4, 0.2],
		[WildsPlaceParts.Part.FLOWER_TUB, 2.0, 0.6, 0.0],
	],
	[
		[WildsAlleyParts.Part.YARD_APPLE, -1.4, -0.8, 0.0],
		[WildsAlleyParts.Part.YARD_SKEPS, 1.6, 0.2, -0.3],
	],
	[
		[WildsAlleyParts.Part.YARD_SAW, -0.4, 0.4, 0.0],
		[WildsPlaceParts.Part.WOODPILE, 0.6, -2.2, 0.0],
	],
	[
		[WildsAlleyParts.Part.YARD_COOP, 0.6, -0.4, 0.15],
		[WildsPlaceParts.Part.HAYSTACK, -2.4, -0.8, 0.0],
	],
]
const HOMELY_COUNT: int = 3
## A cerca entre a horta de uma casa e a da vizinha: sai do fundo delas para o meio.
const FENCE_SHARE: float = 0.7
const FENCE_IN: float = 1.2
const FENCE_OFF_PATH: float = 1.7
## À beira da trilha: cercas dos dois lados dela e um canteiro atrás de cada uma.
const LINED_OUT: float = 1.7
const LINED_FIRST: float = 1.9
const LINED_STEP: float = 3.05
const LINED_COUNT: int = 2
const BED_OUT: float = 3.4
const BED_IN: float = 3.4
## O que se larga pelo quintal, onde couber: tantas tentativas, até tantas coisas.
const CLUTTER: Array[int] = [
	WildsPlaceParts.Part.WOODPILE,
	WildsPlaceParts.Part.BARREL,
	WildsAlleyParts.Part.YARD_APPLE,
	WildsPlaceParts.Part.CRATE,
	WildsPlaceParts.Part.HAYSTACK,
	WildsAlleyParts.Part.YARD_HANDCART,
	WildsPlaceParts.Part.BARREL,
	WildsAlleyParts.Part.YARD_STAVES,
	WildsPlaceParts.Part.FLOWER_TUB,
	WildsAlleyParts.Part.YARD_SKEPS,
	WildsAlleyParts.Part.YARD_BEDS,
	WildsPlaceParts.Part.CRATE,
]
const CLUTTER_TRIES: int = 34
const MOST_CLUTTER: int = 14
## Quem trabalha numa peça fica até tantos metros à frente dela; as galinhas vão mais longe.
const WORK_ROOM: float = 1.9
const HEN_ROOM: float = 5.6
const HEN_HALF: float = 2.8
## O chão de uma peça sem caixa, a folga entre elas e a do caminho, e a roda livre do meio.
const SOFT_BOX: Vector3 = Vector3(1.5, 1.0, 1.5)
const APART: float = 0.2
const OFF_WALK: float = 0.4
const RING: float = 3.5
const LAST_WORKED: int = WildsAlleyParts.Part.YARD_WELL


## Um quintal pronto, para quem anda e trabalha nele.
class Yard:
	var block: Vector2i
	var trade: Trade
	var middle: Vector2
	var ground: Rect2
	var alleys: Array[WildsHavenAlleys.Alley] = []
	## [peça, ponto, giro] de tudo o que veio das listas daqui.
	var pieces: Array[Array] = []
	## As trilhas dos becos ao meio: [boca, dobra] de cada um, na ordem de alleys.
	var paths: Array[PackedVector2Array] = []
	## O chão que cada peça toma, com o de quem trabalha nela.
	var lots: Array[WildsPlaceLot] = []


var _plan: WildsHavenPlan
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(plan: WildsHavenPlan) -> void:
	_plan = plan


static func trade_of(block: Vector2i) -> Trade:
	return posmod(block.x * 3 + block.y * 4, Trade.size()) as Trade


## O chão do quintal: o quarteirão menos as casas e, do lado aberto, menos a feira ou as lojas do
## largo (shops_deep, 0 se é feira).
static func ground_of(rect: Rect2, open: Vector2, shops_deep: float = 0.0) -> Rect2:
	var inner: Rect2 = rect.grow(-WildsHavenPlan.DEEPEST_HOUSE - CLEAR_OF_HOUSES)

	if open != Vector2.ZERO:
		var deep: float = WildsHavenPlan.MARKET_RADIUS * 2.0 if shops_deep == 0.0 else shops_deep
		var kept: float = deep - WildsHavenPlan.DEEPEST_HOUSE

		inner.size -= open.abs() * kept
		inner.position += (open.abs() - open) * 0.5 * kept

	return inner


func furnish(
	block: Vector2i, inner: Rect2, alleys: Array[WildsHavenAlleys.Alley], painter: WildsHavenStreets
) -> void:
	var yard: Yard = Yard.new()
	var cells: Array[Vector2i] = []
	var scenes: Array = []

	_dice.seed = hash(Vector3i(block.x, block.y, SALT))
	yard.block = block
	yard.trade = trade_of(block)
	yard.middle = inner.get_center()
	yard.ground = inner
	yard.alleys = alleys

	if minf(inner.size.x, inner.size.y) < LEAST_YARD:
		_plant(inner.get_center())

		return

	_settle_middle(yard, painter)

	for index in COLUMNS * COLUMNS:
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(index % COLUMNS, index / COLUMNS)

		if cell != MIDDLE:
			cells.append(cell)

	for alley in alleys:
		var turn: Vector2 = _walk_in(yard, alley, painter)

		cells = cells.filter(
			func(cell: Vector2i) -> bool:
				var spot: Vector2 = _spot_of(cell, inner)
				var on_path: Vector2 = Geometry2D.get_closest_point_to_segment(
					spot, alley.mouth(), turn
				)

				return cell != MIDDLE + Vector2i(alley.out) and on_path.distance_to(spot) > OFF_PATH
		)

	_fence_plots(yard, inner)
	_shuffle(cells)
	# Os ofícios ficam nos lados, à vista de quem chega ao meio; o resto, nos cantos.
	cells.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool: return _corners_in(a) < _corners_in(b)
	)
	scenes.append_array(WORK[yard.trade])
	scenes.append_array(_homely_for(yard.trade))

	for index in cells.size():
		var spot: Vector2 = _spot_of(cells[index], inner)

		if index < scenes.size():
			_set_scene(yard, spot, scenes[index])

			if index < WORK[yard.trade].size():
				painter.add_tread(
					spot.move_toward(yard.middle, 1.0),
					minf(WORK_TREAD, minf(inner.size.x, inner.size.y) / COLUMNS * 0.5)
				)
		else:
			_plant(spot, yard)

	for index in alleys.size():
		_line_path(yard, index)

	_scatter(yard)

	_plan.yards.append(yard)


func _spot_of(cell: Vector2i, inner: Rect2) -> Vector2:
	return inner.position + inner.size / COLUMNS * (Vector2(cell) + Vector2.ONE * 0.5)


func _corners_in(cell: Vector2i) -> int:
	return int(cell.x != MIDDLE.x and cell.y != MIDDLE.y)


## O meio: poço nos quintais de trabalho, árvore com bancos em volta nos outros.
func _settle_middle(yard: Yard, painter: WildsHavenStreets) -> void:
	var most: float = minf(yard.ground.size.x, yard.ground.size.y) * 0.5

	painter.add_tread(
		yard.middle, minf(WORK_YARD_TREAD if yard.trade <= Trade.TAVERN else HOME_YARD_TREAD, most)
	)

	if yard.trade <= Trade.LAUNDRY:
		_put(yard, WildsAlleyParts.Part.YARD_WELL, yard.middle, _dice.randf() * TAU)

		return

	_put(yard, WildsAlleyParts.Part.YARD_TREE, yard.middle, _dice.randf() * TAU)

	for index in 3:
		var out: Vector2 = Vector2.from_angle(TAU * index / 3.0 + _dice.randf() * 0.5)

		_put(
			yard,
			WildsPlaceParts.Part.BENCH,
			yard.middle + out * BENCH_OUT,
			WildsPlaceSink.yaw_toward(out)
		)


## A trilha do beco ao meio, em dois trechos retos; devolve a dobra dela.
func _walk_in(yard: Yard, alley: WildsHavenAlleys.Alley, painter: WildsHavenStreets) -> Vector2:
	var mouth: Vector2 = alley.mouth()
	var turn: Vector2 = mouth - alley.out * (mouth - yard.middle).dot(alley.out)

	painter.add_path(mouth + alley.out * 0.5, turn, WildsHavenAlleys.PATH_HALF)
	painter.add_path(turn, yard.middle, WildsHavenAlleys.PATH_HALF)
	yard.paths.append(PackedVector2Array([mouth, turn]))

	return turn


## Cercas curtas entre os cantos, do fundo das casas para o meio, fora das trilhas.
func _fence_plots(yard: Yard, inner: Rect2) -> void:
	for way in WildsPlaceTown.DIRECTIONS:
		var out: Vector2 = Vector2(way)
		var along: Vector2 = out.orthogonal()

		for side: float in [-0.5, 0.5]:
			var spot: Vector2 = (
				inner.get_center()
				+ out * ((inner.size * out).length() * 0.5 - FENCE_IN)
				+ along * side * (inner.size * along).length() / COLUMNS
			)
			var is_clear: bool = yard.paths.all(
				func(path: PackedVector2Array) -> bool:
					var near: Vector2 = Geometry2D.get_closest_point_to_segment(
						spot, path[0], path[1]
					)

					return near.distance_to(spot) > FENCE_OFF_PATH
			)

			if is_clear and _dice.randf() < FENCE_SHARE:
				_put(yard, WildsAlleyParts.Part.YARD_FENCE, spot, WildsPlaceSink.yaw_toward(along))


func _homely_for(trade: Trade) -> Array[Array]:
	var own: Array = WORK[trade].map(func(scene: Array) -> int: return scene[0][0])
	var fresh: Array[Array] = []

	for scene in HOMELY:
		if not scene.any(func(entry: Array) -> bool: return own.has(entry[0])):
			fresh.append(scene)

	while fresh.size() > HOMELY_COUNT:
		fresh.remove_at(_dice.randi() % fresh.size())

	return fresh


func _set_scene(yard: Yard, spot: Vector2, scene: Array) -> void:
	var ahead: Vector2 = spot.direction_to(yard.middle)
	var across: Vector2 = -ahead.orthogonal()
	var yaw: float = WildsPlaceSink.yaw_toward(ahead)

	for entry: Array in scene:
		_put(yard, entry[0], spot + across * entry[1] + ahead * entry[2], yaw + entry[3])


func _put(yard: Yard, part: int, spot: Vector2, yaw: float) -> void:
	yard.pieces.append([part, spot, yaw])
	yard.lots.append(_lot_of(part, spot, yaw, true))
	_plan.put(part, spot, yaw)


## O chão da peça; with_room, também o de quem trabalha na frente dela.
static func _lot_of(part: int, spot: Vector2, yaw: float, with_room: bool) -> WildsPlaceLot:
	var ahead: Vector2 = WildsPlaceSink.facing(yaw)
	var box: Array[Vector3] = WildsPlaceParts.collider_of(part)
	var size: Vector3 = box[0] if box[0] != Vector3.ZERO else SOFT_BOX
	var half: Vector2 = Vector2(size.x, size.z) * 0.5
	var room: float = 0.0

	if with_room and part == WildsAlleyParts.Part.YARD_COOP:
		room = HEN_ROOM
		half.x = HEN_HALF
	elif with_room and part >= WildsAlleyParts.Part.YARD_COOPER and part <= LAST_WORKED:
		room = WORK_ROOM

	return WildsPlaceLot.new(
		spot + ahead * (box[1].z + room * 0.5), ahead, half + Vector2(0.0, room * 0.5)
	)


## Põe a peça se ela cabe: dentro do quintal, longe das outras, dos caminhos e da roda do meio.
func _fit(yard: Yard, part: int, spot: Vector2, yaw: float) -> bool:
	var lot: WildsPlaceLot = _lot_of(part, spot, yaw, false).grown(APART)
	var taken: WildsPlaceLot = _lot_of(part, spot, yaw, true).grown(APART)

	if lot.distance_to(yard.middle) < RING:
		return false

	for point in lot.outline() + PackedVector2Array([lot.center]):
		if not yard.ground.has_point(point) or _on_walk(yard, point):
			return false

	for other in yard.lots:
		if other.overlaps(taken):
			return false

	_put(yard, part, spot, yaw)

	return true


func _on_walk(yard: Yard, point: Vector2) -> bool:
	return yard.paths.any(
		func(path: PackedVector2Array) -> bool:
			var walked: float = WildsHavenAlleys.PATH_HALF + OFF_WALK
			var on_way: Vector2 = Geometry2D.get_closest_point_to_segment(point, path[0], path[1])
			var on_turn: Vector2 = Geometry2D.get_closest_point_to_segment(
				point, path[1], yard.middle
			)

			return on_way.distance_to(point) < walked or on_turn.distance_to(point) < walked
	)


## Cercas e canteiros dos dois lados da trilha que entra pelo beco.
func _line_path(yard: Yard, index: int) -> void:
	var out: Vector2 = yard.alleys[index].out
	var mouth: Vector2 = yard.paths[index][0]
	# A boca é o fundo da casa mais funda; o quintal começa um pouco depois.
	var inset: float = (mouth - yard.middle).dot(out) - (yard.ground.size * out).length() * 0.5

	for side: float in [-1.0, 1.0]:
		var aside: Vector2 = out.orthogonal() * side
		var start: Vector2 = mouth - out * maxf(inset, 0.0)
		var yaw: float = WildsPlaceSink.yaw_toward(aside)

		_fit(yard, WildsAlleyParts.Part.YARD_BEDS, start + aside * BED_OUT - out * BED_IN, yaw)

		for step in LINED_COUNT:
			_fit(
				yard,
				WildsAlleyParts.Part.YARD_FENCE,
				start + aside * LINED_OUT - out * (LINED_FIRST + step * LINED_STEP),
				yaw
			)


## O que sobra do chão ganha coisas largadas, viradas mais ou menos para o meio.
func _scatter(yard: Yard) -> void:
	var first: int = _dice.randi() % CLUTTER.size()
	var count: int = 0

	for try in CLUTTER_TRIES:
		var spot: Vector2 = (
			yard.ground.position + yard.ground.size * Vector2(_dice.randf(), _dice.randf())
		)
		var yaw: float = WildsPlaceSink.yaw_toward(spot.direction_to(yard.middle))
		var part: int = CLUTTER[(first + count) % CLUTTER.size()]

		if _fit(yard, part, spot, yaw + _dice.randf_range(-0.4, 0.4)):
			count += 1

		if count == MOST_CLUTTER:
			return


## Pomar: uma ou duas árvores fora do prumo, onde couberem (yard nulo: um quintal só de pomar).
func _plant(spot: Vector2, yard: Yard = null) -> void:
	for index in 1 + _dice.randi() % 2:
		var part: int = (
			WildsAlleyParts.Part.YARD_APPLE
			if _dice.randf() < 0.65
			else WildsAlleyParts.Part.YARD_TREE
		)
		var at: Vector2 = spot + Vector2(index * 3.8 - 1.4, _dice.randf_range(-1.8, 1.8))
		var yaw: float = _dice.randf() * TAU

		if yard == null:
			_plan.put(part, at, yaw, Vector3.ONE * _dice.randf_range(0.75, 1.0))
		else:
			_fit(yard, part, at, yaw)


func _shuffle(cells: Array[Vector2i]) -> void:
	for index in range(cells.size() - 1, 0, -1):
		var other: int = _dice.randi() % (index + 1)
		var held: Vector2i = cells[index]

		cells[index] = cells[other]
		cells[other] = held
