class_name WildsSpirePlan
extends RefCounted
## A planta de Spirewick, a cidade-jardim em roda da Agulha: o largo com um anel de canteiros,
## quatro alamedas floridas dos portões até ele, a rua do Pavio e a ruela dos jardins em roda, e
## quatro caramanchões de glicínia que saem do largo e dão cada um numa praça: a feira de velas e
## flores, o tanque das ninfeias, a fundição do sino e o pomar das colmeias, de onde vem a cera.
## Fora do muro, nos cantos, os campos de lavanda e as macieiras.
## Não depende do relevo nem da semente do mundo: desenha-se uma vez e depois só se lê. Medidas e
## sorteios são números do Claude, o dono não escolheu nenhum. Referências: a cidade redonda de
## Palmanova e a praça de Lucca; as cidades de Fontaine, em Genshin Impact, pelo claro e lilás.

const TOWN: String = "Medium city"
const WALL: float = 205.0
const PLAZA: float = 30.5
## Raio e metade da largura de cada rua em roda: o largo, a do Pavio e a ruela dos jardins.
const ROUND: Vector2 = Vector2(46.0, 4.0)
const WICK_STREET: Vector2 = Vector2(106.0, 3.4)
const GARDEN_LANE: Vector2 = Vector2(160.0, 1.8)
const WALL_LANE: Vector2 = Vector2(217.0, 1.5)
const RING_STEPS: int = 64
const AVENUE_HALF: float = 5.5
const AVENUE_END: float = 192.0
const GATE_HALF: float = 4.0
const ROAD_END: float = 232.0
const WALK_HALF: float = 1.75
const WALK: Vector2 = Vector2(50.0, 101.0)
const WALK_STEP: float = 4.0
const SQUARE: Vector2 = Vector2(133.0, 14.0)
## As praças, na ordem de square_at.
const MARKET: int = 0
const POND: int = 1
const FOUNDRY: int = 2
const ORCHARD: int = 3
## Do meio da rua à fachada, além da beira dela.
const AVENUE_SETBACK: float = 3.6
const WALL_PIECES: int = 26
const WALL_PIECE: float = 12.0
const TOWER_JOINTS: Array[int] = [5, 10, 16, 21]
const GATE_REACH: float = 9.7

const TOWN_HOUSES: Array[int] = [
	WildsSpireParts.Part.WICK_CORNER,
	WildsSpireParts.Part.WICK_TALL_B,
	WildsSpireParts.Part.WICK_LONG,
	WildsSpireParts.Part.WICK_TWIN,
	WildsSpireParts.Part.WICK_TALL,
	WildsSpireParts.Part.WICK_HALL,
	WildsSpireParts.Part.WICK_LONG_B,
	WildsSpireParts.Part.WICK_CORNER_B,
]
const GARDEN_HOUSES: Array[int] = [
	WildsSpireParts.Part.WICK_GARDEN,
	WildsSpireParts.Part.WICK_TALL,
	WildsSpireParts.Part.WICK_GARDEN_B,
	WildsSpireParts.Part.WICK_LONG_B,
	WildsSpireParts.Part.WICK_GARDEN,
	WildsSpireParts.Part.WICK_TALL_B,
]
static var _plan: WildsSpireLayout
static var _lock: Mutex = Mutex.new()


## A planta da cidade, feita uma vez só.
static func of(place: WildsPlace) -> WildsSpireLayout:
	_lock.lock()

	if _plan == null or _plan.place.center != place.center:
		_plan = _draw(WildsSpireLayout.new(place, Vector2.DOWN))

	_lock.unlock()

	return _plan


## O lugar da cidade entre os do andar (null sem ela).
static func place_among(places: Array[WildsPlace]) -> WildsPlace:
	for place in places:
		if place.layout is WildsSpireLayout:
			return place

	return null


## O meio de cada praça, a partir da Agulha: feira, tanque, fundição e pomar.
static func square_at(index: int) -> Vector2:
	return Vector2.from_angle(PI * 0.25 - PI * 0.5 * index) * SQUARE.x


static func _draw(layout: WildsSpireLayout) -> WildsSpireLayout:
	layout.wall_radius = WALL
	_lay_streets(layout)
	_raise_wall(layout)
	_line_houses(layout)
	WildsSpireDressing.dress(layout)
	layout.sort_by_chunk()

	return layout


static func ring(center: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()

	for index in RING_STEPS + 1:
		points.append(center + Vector2.from_angle(TAU * index / RING_STEPS) * radius)

	return points


static func _lay_streets(layout: WildsSpireLayout) -> void:
	var center: Vector2 = layout.place.center
	var gaps: PackedVector3Array = PackedVector3Array()
	var avenues: Array[PackedVector2Array] = []

	layout.streets.add_square(center, PLAZA)

	for street: Vector2 in [ROUND, WICK_STREET]:
		layout.streets.add_street(ring(center, street.x), street.y, true)

	layout.streets.add_street(ring(center, GARDEN_LANE.x), GARDEN_LANE.y, true)
	layout.streets.add_street(ring(center, WALL_LANE.x), WALL_LANE.y, false)

	for quarter in 4:
		var way: Vector2 = Vector2.from_angle(PI * 0.5 * quarter)
		var slant: Vector2 = way.rotated(PI * 0.25)
		var avenue: PackedVector2Array = PackedVector2Array(
			[center + way * (ROUND.x + ROUND.y - 0.5), center + way * AVENUE_END]
		)

		layout.streets.add_street(
			PackedVector2Array([center + way * PLAZA, center + way * ROUND.x]), GATE_HALF, true
		)
		layout.streets.add_street(avenue, AVENUE_HALF, true)
		layout.streets.add_street(
			PackedVector2Array([avenue[1], center + way * ROAD_END]), GATE_HALF, true
		)
		layout.streets.add_street(
			PackedVector2Array(
				[center + slant * PLAZA, center + slant * (SQUARE.x - SQUARE.y + 1.0)]
			),
			WALK_HALF,
			true
		)
		layout.streets.add_street(
			PackedVector2Array(
				[center + slant * (SQUARE.x + SQUARE.y - 1.0), center + slant * GARDEN_LANE.x]
			),
			WALK_HALF,
			true
		)
		avenues.append(avenue)

		for street: Vector2 in [WICK_STREET, GARDEN_LANE]:
			var crossing: Vector2 = center + way * street.x

			gaps.append(Vector3(crossing.x, crossing.y, street.y + AVENUE_HALF * 0.9))

	for index in 4:
		var middle: Vector2 = center + square_at(index)

		if index == ORCHARD:
			layout.yards.append(
				WildsPlaceLot.new(middle, middle.direction_to(center), Vector2.ONE * SQUARE.y)
			)
		else:
			layout.streets.add_square(middle, SQUARE.y)

	layout.settle_streets()

	for avenue in avenues:
		WildsPlaceSidewalk.line_street(layout, avenue, AVENUE_HALF, gaps)


## O muro redondo: lances retos de portão a portão, com uma torre a cada cinco ou seis.
static func _raise_wall(layout: WildsSpireLayout) -> void:
	var margin: float = asin(GATE_REACH / WALL)
	var center: Vector2 = layout.place.center

	for quarter in 4:
		var start: float = PI * 0.5 * quarter + margin
		var turn: float = (PI * 0.5 - margin * 2.0) / WALL_PIECES
		var long: float = 2.0 * WALL * sin(turn * 0.5)

		for index in WALL_PIECES:
			var out: Vector2 = Vector2.from_angle(start + turn * (index + 0.5))

			put_both(
				layout,
				WildsSpireParts.Part.WALL_RUN,
				center + out * WALL * cos(turn * 0.5),
				WildsPlaceSink.yaw_toward(out),
				Vector3(long / WALL_PIECE, 1.0, 1.0)
			)

		for joint in TOWER_JOINTS:
			var out: Vector2 = Vector2.from_angle(start + turn * joint)

			put_both(
				layout,
				WildsSpireParts.Part.WALL_TOWER,
				center + out * WALL,
				WildsPlaceSink.yaw_toward(out)
			)


## A peça de perto e a de longe dela, no mesmo lugar.
static func put_both(
	layout: WildsSpireLayout, part: int, spot: Vector2, yaw: float, scale: Vector3 = Vector3.ONE
) -> void:
	layout.put(part, spot, yaw, scale)
	layout.put(WildsSpireParts.FAR_OF[part], spot, yaw, scale)


static func _line_houses(layout: WildsSpireLayout) -> void:
	var center: Vector2 = layout.place.center
	var round_edge: float = ROUND.y + 0.9
	var wick_edge: float = WICK_STREET.y + 1.3
	var lane_edge: float = GARDEN_LANE.y + 2.8

	# As quatro casas fora do muro, de frente para o caminho em volta dele.
	for quarter in 4:
		var slant: Vector2 = Vector2.from_angle(PI * 0.25 + PI * 0.5 * quarter)

		for side: float in [-0.12, 0.12]:
			var out: Vector2 = slant.rotated(side)
			var part: int = GARDEN_HOUSES[(quarter * 2 + int(side > 0.0)) % GARDEN_HOUSES.size()]

			layout.put_house(part, center + out * (WALL_LANE.x + WALL_LANE.y + 4.0), -out, 1.0)

	for quarter in 4:
		var way: Vector2 = Vector2.from_angle(PI * 0.5 * quarter)

		for side: float in [1.0, -1.0]:
			_row(
				layout,
				PackedVector2Array([center + way * 53.0, center + way * 197.0]),
				side * (AVENUE_HALF + AVENUE_SETBACK),
				TOWN_HOUSES,
				Vector2(1.2, 3.4),
				quarter * 3 + int(side)
			)

	_row(layout, ring(center, ROUND.x), round_edge, TOWN_HOUSES, Vector2(0.9, 2.0), 2)
	_row(layout, ring(center, WICK_STREET.x), wick_edge, TOWN_HOUSES, Vector2(1.6, 5.0), 4)
	_row(layout, ring(center, WICK_STREET.x), -wick_edge, TOWN_HOUSES, Vector2(2.4, 6.0), 1)
	_row(layout, ring(center, GARDEN_LANE.x), lane_edge, GARDEN_HOUSES, Vector2(6.0, 13.0), 0)
	_row(layout, ring(center, GARDEN_LANE.x), -lane_edge, GARDEN_HOUSES, Vector2(6.0, 13.0), 3)


## Casas de um lado de uma rua, reta ou em roda, cada uma no primeiro vão em que couber. aside: do
## meio da rua à fachada, positivo à direita de quem anda (nas ruas em roda, para fora).
static func _row(
	layout: WildsSpireLayout,
	street: PackedVector2Array,
	aside: float,
	palette: Array[int],
	gaps: Vector2,
	pick: int
) -> void:
	var curve: Curve2D = Curve2D.new()
	var cursor: float = 0.0

	for point in street:
		curve.add_point(point)

	while cursor < curve.get_baked_length():
		var part: int = palette[posmod(pick, palette.size())]
		var width: float = WildsPlaceParts.size_of(part).x
		var middle: float = cursor + width * 0.5
		var here: Vector2 = curve.sample_baked(middle)
		var along: Vector2 = curve.sample_baked(middle - 1.0).direction_to(
			curve.sample_baked(middle + 1.0)
		)
		var out: Vector2 = along.orthogonal() * signf(aside)

		if (
			middle < curve.get_baked_length()
			and layout.put_house(part, here + out * absf(aside), -out, gaps.x)
		):
			cursor += width + layout.random.randf_range(gaps.x, gaps.y)
			pick += 1
		else:
			cursor += 1.0
			pick += int(layout.random.randf() < 0.3)
