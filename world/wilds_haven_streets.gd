class_name WildsHavenStreets
extends RefCounted
## As ruas dos quarteirões de Glasshaven, todas retas e no rumo dos eixos: uma em cada vão da grade
## de WildsPlaceTown, o largo inteiro calçado e o caminho de terra ao pé do muro. Nenhuma entra no
## trecho feito à mão, que tem o chão dele. A grade de 1 m que o shader do chão lê (WildsRoadMap)
## sai de faixas de cor inteira: medir ponto a ponto uma cidade de 700 m levaria segundos.

## Do quarteirão mais de fora ao portão.
const TO_GATE: float = 20.0
## Toco de rua mais curto que isto, entre um dos buracos e a rua seguinte, não se calça.
const LEAST_STREET: float = 12.0


class Street:
	var from: Vector2
	var to: Vector2
	var half: float
	var is_paved: bool
	## Trilha de gente a pé: terra sem sulco de roda.
	var is_path: bool = false

	func _init(of_from: Vector2, of_to: Vector2, of_half: float, paved_over: bool) -> void:
		from = of_from
		to = of_to
		half = of_half
		is_paved = paved_over

	func rect() -> Rect2:
		var side: Vector2 = from.direction_to(to).orthogonal().abs() * half

		return Rect2(from, to - from).abs().grow_individual(side.x, side.y, side.x, side.y)


## As calçadas de pedra (sem o largo e sem o caminho do muro).
var paved: Array[Street] = []

## Onde nenhuma rua entra: o trecho feito à mão e a estufa grande.
var _holes: Array[Rect2] = []
var _place: WildsPlace
var _streets: WildsPlaceStreets
var _plain: Array[Street] = []
var _squares: PackedVector3Array = PackedVector3Array()
var _treads: PackedVector3Array = PackedVector3Array()


func _init(place: WildsPlace, streets: WildsPlaceStreets) -> void:
	_place = place
	_streets = streets
	_holes = [GlasshavenSite.region(), GlasshouseSite.lot(place)]


func lay() -> void:
	var side: int = WildsPlaceTown.blocks_per_side(_place)
	var pitch: float = WildsPlaceTown.BLOCK_PITCH
	var square: Rect2 = WildsPlaceTown.square_rect(_place).grow(WildsPlaceTown.STREET * 0.5)
	var reach: float = side * pitch * 0.5
	var wall: float = _place.core_half - WildsPlaceTown.WALL_INSET - WildsHavenPlan.WALL_LANE_INSET

	for index in range(1, side):
		var across: float = index * pitch - reach
		var is_avenue: bool = is_zero_approx(across)
		var half: float = WildsHavenPlan.AVENUE_HALF if is_avenue else WildsHavenPlan.STREET_HALF
		var end: float = reach + TO_GATE if is_avenue else wall

		_lay_street(Vector2(across, -end), Vector2(across, end), half, true)
		_lay_street(Vector2(-end, across), Vector2(end, across), half, true)

	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		for line: float in [-wall, wall]:
			var edge: Vector2 = way.orthogonal().abs() * line

			_lay_street(edge - way * wall, edge + way * wall, WildsHavenPlan.WALL_LANE_HALF, false)

	_pave_square(square)


## O largo inteiro calçado: um retângulo só na grade, e fileiras juntas para quem pergunta se o
## ponto está na rua (um trecho da largura do largo teria pontas redondas, por cima das casas).
func _pave_square(square: Rect2) -> void:
	var middle: float = square.get_center().y
	var rows: int = ceili(square.size.y / (WildsHavenPlan.STREET_HALF * 2.0))
	var step: float = square.size.y / rows

	_plain.append(
		Street.new(
			Vector2(square.position.x, middle),
			Vector2(square.end.x, middle),
			square.size.y * 0.5,
			true
		)
	)

	for row in rows:
		var line: float = square.position.y + (row + 0.5) * step

		_streets.add_street(
			PackedVector2Array([Vector2(square.position.x, line), Vector2(square.end.x, line)]),
			step * 0.5,
			true
		)


## Largo redondo (as pracinhas de feira).
func add_square(center: Vector2, radius: float) -> void:
	_streets.add_square(center, radius)
	_squares.append(Vector3(center.x, center.y, radius))


## Trilha de terra entre dois pontos, no rumo de um dos eixos (beco e quintal).
func add_path(from: Vector2, to: Vector2, half: float) -> void:
	var path: Street = Street.new(from, to, half, false)

	if from.distance_to(to) < half:
		return

	path.is_path = true
	_plain.append(path)
	_streets.add_path(from, to, half)


## A beira pisada da rua de trás, entre o calçamento e as casas. Só na grade: são centenas, e quem
## pergunta se um ponto é de rua já tem a rua ao lado.
func add_verge(from: Vector2, to: Vector2, half: float) -> void:
	var verge: Street = Street.new(from, to, half, false)

	verge.is_path = true
	_plain.append(verge)


## Chão pisado em roda, sem relva (o meio do quintal, a frente da oficina).
func add_tread(center: Vector2, radius: float) -> void:
	_streets.add_path(center, center, radius)
	_treads.append(Vector3(center.x, center.y, radius))


## O ponto está também noutra rua calçada que não `own`.
func is_crossing(own: Street, spot: Vector2) -> bool:
	return paved.any(
		func(street: Street) -> bool:
			return street != own and street.rect().grow(1.0).has_point(spot)
	)


## Quantas ruas calçadas passam no ponto.
func crossings_at(spot: Vector2) -> int:
	return paved.reduce(
		func(count: int, street: Street) -> int:
			return count + int(street.rect().grow(1.0).has_point(spot)),
		0
	)


## A grade de todas as ruas postas.
func measure() -> WildsRoadMap:
	var map: WildsRoadMap = WildsRoadMap.new()
	var core: Rect2 = _place.core()
	var bands: Array[Array] = []

	map.area = Rect2(core.position.floor(), core.size.ceil() + Vector2.ONE)
	map.image = Image.create_empty(
		int(map.area.size.x), int(map.area.size.y), false, Image.FORMAT_RGBAH
	)
	map.image.fill(Color(WildsRoadMap.REACH, 0.0, 0.0, 0.0))

	for street: Street in paved + _plain:
		_cut_in_bands(street, bands)

	# Da mais longe da pista para a de dentro: onde duas ruas se cruzam vale a mais perto do meio.
	bands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])

	for band in bands:
		var area: Rect2 = band[1]

		map.image.fill_rect(
			Rect2i(Vector2i(area.position - map.area.position), Vector2i(area.size)), band[2]
		)

	for square in _squares:
		_stamp_circle(map, square, 0.0, WildsPlaceStreets.PAVED_ALONG)

	for tread in _treads:
		_stamp_circle(map, tread, WildsPlaceStreets.PATH_ASIDE, WildsPlaceStreets.PATH_ALONG)

	return map


func _lay_street(from: Vector2, to: Vector2, half: float, is_paved: bool) -> void:
	_cut_street(_place.center + from, _place.center + to, half, is_paved, _holes.duplicate())


## A rua menos o que cai no primeiro dos `holes`, e assim por diante com o que sobra.
func _cut_street(
	start: Vector2, end: Vector2, half: float, is_paved: bool, holes: Array[Rect2]
) -> void:
	var way: Vector2 = start.direction_to(end)
	var hole: Rect2
	var entry: float
	var leave: float

	if holes.is_empty():
		_keep(paved if is_paved else _plain, start, end, half, is_paved)

		return

	hole = holes.pop_front()

	if not Rect2(start, end - start).abs().grow(half).intersects(hole):
		_cut_street(start, end, half, is_paved, holes)

		return

	entry = (hole.position - start).dot(way)
	leave = (hole.end - start).dot(way)

	if entry > LEAST_STREET:
		_cut_street(start, start + way * entry, half, is_paved, holes.duplicate())

	if leave < start.distance_to(end) - LEAST_STREET:
		_cut_street(start + way * leave, end, half, is_paved, holes.duplicate())


func _keep(into: Array[Street], from: Vector2, to: Vector2, half: float, is_paved: bool) -> void:
	into.append(Street.new(from, to, half, is_paved))
	_streets.add_street(PackedVector2Array([from, to]), half, is_paved)


## Uma faixa de 1 m para cada distância do meio da rua: [metros à beira, retângulo, cor].
func _cut_in_bands(street: Street, bands: Array[Array]) -> void:
	var way: Vector2 = street.from.direction_to(street.to).abs()
	var side: Vector2 = way.orthogonal().abs()
	var along: float = (
		WildsPlaceStreets.PAVED_ALONG if street.is_paved else WildsPlaceStreets.LANE_ALONG
	)
	var reach: int = ceili(street.half + WildsRoadMap.REACH)
	var start: Vector2 = street.from.min(street.to)
	var length: Vector2 = way * (street.from.distance_to(street.to) + 1.0)

	along = WildsPlaceStreets.PATH_ALONG if street.is_path else along

	for offset in range(-reach, reach + 1):
		# A trilha não cai num metro inteiro: mede-se da linha dela ao ponto da grade.
		var aside: float = offset - fposmod(start.dot(side), 1.0)
		var away: float = minf(absf(aside) - street.half, WildsRoadMap.REACH)

		aside = WildsPlaceStreets.PATH_ASIDE if street.is_path else aside
		bands.append(
			[
				away,
				Rect2((start + side * offset).floor(), length + side),
				Color(away, aside, along, 0.0)
			]
		)


## aside e along: o que a grade guarda além dos metros à beira (WildsRoadMap).
func _stamp_circle(map: WildsRoadMap, circle: Vector3, aside: float, along: float) -> void:
	var reach: int = ceili(circle.z + WildsRoadMap.REACH)
	var middle: Vector2i = Vector2i(Vector2(circle.x, circle.y) - map.area.position)

	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var cell: Vector2i = middle + Vector2i(x, y)
			var away: float = (
				(map.area.position + Vector2(cell)).distance_to(Vector2(circle.x, circle.y))
				- circle.z
			)

			if away < map.image.get_pixelv(cell).r:
				map.image.set_pixelv(cell, Color(away, aside, along, 0.0))
