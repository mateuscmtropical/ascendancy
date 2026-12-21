class_name WildsPlaceSidewalk
extends RefCounted
## A calçada de lajes com meio-fio alto das ruas calçadas de vila e cidade: peças de 2 m de cada
## lado da pista e em volta do largo, com um vão onde a ruela entra, onde a rua encontra o largo e
## nas pontas. Tem colisão: o jogador sobe o degrau (StepClimber.STEP_HEIGHT é maior que HEIGHT).
## Referência: as ruas de Novigrad (The Witcher 3) e as da vila inicial.

## Do meio-fio à beira da rua, e quanto ela sobe acima da pista. Números do Claude, o dono não
## escolheu; os mesmos de build_sidewalk em tools_src/build_village_goods.py.
const WIDTH: float = 1.4
const HEIGHT: float = 0.12
const PIECE: float = 2.0
const BOX: Vector3 = Vector3(PIECE, HEIGHT, WIDTH)
## Meio da peça mais que isto para dentro da beira, ela estaria atravessada na pista.
const DEEPEST: float = WIDTH * 0.5 + 0.35
const RING_SIDES: int = 42


## Calçada dos dois lados de uma rua de `half` metros para cada lado. gaps: bocas (x, z, raio).
static func line_street(
	layout: WildsPlaceLayout, street: PackedVector2Array, half: float, gaps: PackedVector3Array
) -> void:
	for outline in Geometry2D.offset_polyline(
		street, half - WIDTH * 0.5, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT
	):
		_lay(layout, outline, gaps)


static func ring_square(
	layout: WildsPlaceLayout, center: Vector2, radius: float, gaps: PackedVector3Array
) -> void:
	var ring: PackedVector2Array = PackedVector2Array()

	for index in RING_SIDES:
		ring.append(center + Vector2.from_angle(TAU * index / RING_SIDES) * (radius - WIDTH * 0.5))

	_lay(layout, ring, gaps)


static func _lay(
	layout: WildsPlaceLayout, outline: PackedVector2Array, gaps: PackedVector3Array
) -> void:
	# O meio-fio é o lado de dentro do contorno: ele tem de girar sempre para o mesmo lado.
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()

	for index in outline.size():
		_lay_edge(layout, outline[index], outline[(index + 1) % outline.size()], gaps)


static func _lay_edge(
	layout: WildsPlaceLayout, from: Vector2, to: Vector2, gaps: PackedVector3Array
) -> void:
	var count: int = maxi(roundi(from.distance_to(to) / PIECE), 1)
	var stretch: Vector3 = Vector3(from.distance_to(to) / count / PIECE, 1.0, 1.0)

	if from.is_equal_approx(to):
		return

	for index in count:
		var spot: Vector2 = from.lerp(to, (index + 0.5) / count)

		if layout.street_distance(spot) > -DEEPEST and not _is_gap(spot, gaps):
			layout.put(WildsPlaceParts.Part.SIDEWALK, spot, -(to - from).angle(), stretch)


static func _is_gap(spot: Vector2, gaps: PackedVector3Array) -> bool:
	for gap in gaps:
		if Vector2(gap.x, gap.y).distance_to(spot) < gap.z:
			return true

	return false
