class_name BossRoom
extends RefCounted
## Onde se luta com um chefe: a sala dele, com a forma que ela tem (pedido do dono, 28/12: "a área
## de combate é um círculo, e não o ambiente em si"). Quem segura o herói são as paredes de verdade;
## daqui saem só os vãos (doors), que a névoa fecha, e o contorno do piso (outline), por onde o
## chefe anda. A caverna conta os quadrados de chão que se alcançam do meio sem passar por um vão
## (of_cave); a masmorra das armaduras dá o retângulo do cômodo (KeepDungeon). Sem sala, em campo
## aberto (a arena de teste), sobra o círculo de antes: a beira inteira é um vão (is_open).


## Um vão: a linha dele no chão, em metros do mundo, e até onde sobe.
class Doorway:
	var from: Vector2
	var to: Vector2
	var foot: float = 0.0
	var height: float = 6.0

	## Metros da linha até o ponto, para dentro da sala; a sala fica do lado de middle.
	func depth(spot: Vector2, middle: Vector2) -> float:
		return inward(middle).dot(spot - from)

	func inward(middle: Vector2) -> Vector2:
		var way: Vector2 = (to - from).orthogonal().normalized()

		return way * signf(way.dot(middle - from))

	## O ponto está de frente para o vão, e não ao lado dele.
	func faces(spot: Vector2) -> bool:
		var along: float = (spot - from).dot((to - from).normalized())

		return along >= 0.0 and along <= from.distance_to(to)


## Lados do contorno da arena aberta: 128 não se distinguem de um círculo.
const ROUND_SIDES: int = 128
## Mais que isto (m) entre dois quadrados vizinhos de uma caverna é barranco, não piso.
const LEDGE: float = 0.9
const NEIGHBORS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## Quanto o contorno tirado dos quadrados de uma caverna pode ser alisado (em quadrados).
const SMOOTHING: float = 0.8

## O meio da sala, onde o chefe espera.
var middle: Vector3
## O contorno do piso, em (x, z) do mundo.
var outline: PackedVector2Array = PackedVector2Array()
var doors: Array[Doorway] = []
## Mais alto que isto acima do meio, o herói saiu dali.
var ceiling: float = 9.0
## Sem paredes: a beira inteira prende o herói.
var is_open: bool = false
## A cor por cima da névoa dos vãos: ela não recebe luz e, branca, parecia o dia lá fora numa sala
## escura.
var mist: Color = Color.WHITE

## O contorno encolhido, por quanto se encolheu.
var _shrunk: Dictionary[float, PackedVector2Array] = {}


## O círculo em volta de center, para onde não há sala.
static func round_of(center: Vector3, radius: float) -> BossRoom:
	var room: BossRoom = BossRoom.new()

	room.middle = center
	room.is_open = true

	for side in ROUND_SIDES:
		room.outline.append(
			Vector2(center.x, center.z) + Vector2.from_angle(TAU * side / ROUND_SIDES) * radius
		)

	return room


## A sala do chão de uma caverna em volta de center (o ponto da planta), posta no mundo por place.
## gaps: os vãos em metros da planta, [ponta, ponta], cada ponta já dentro da rocha.
static func of_cave(
	ground: CaveFloor, center: Vector3, gaps: Array, height: float, place: Transform3D
) -> BossRoom:
	var room: BossRoom = BossRoom.new()
	var map: BitMap = _reached(ground, Vector2(center.x, center.z), gaps)
	var pieces: Array[PackedVector2Array] = map.opaque_to_polygons(
		Rect2i(Vector2i.ZERO, map.get_size()), SMOOTHING
	)

	room.middle = place * center
	room.ceiling = INF

	for corner in _largest(pieces):
		var spot: Vector2 = ground.corner + (corner - Vector2.ONE * 0.5) * ground.step

		room.outline.append(_flat(place * _raised(spot)))

	for gap: Array in gaps:
		var half_way: Vector2 = (gap[0] + gap[1]) * 0.5

		room.add_door(
			_flat(place * _raised(gap[0])),
			_flat(place * _raised(gap[1])),
			place.origin.y + ground.height_at(half_way.x, half_way.y),
			height
		)

	return room


func add_door(from: Vector2, to: Vector2, foot: float, height: float) -> void:
	var door: Doorway = Doorway.new()

	door.from = from
	door.to = to
	door.foot = foot
	door.height = height
	doors.append(door)


func center() -> Vector2:
	return _flat(middle)


## Metros para fora do contorno; 0 dentro dele.
func outside(point: Vector3) -> float:
	var spot: Vector2 = _flat(point)

	if Geometry2D.is_point_in_polygon(spot, outline):
		return 0.0

	return spot.distance_to(_nearest(spot, outline))


## Dentro da sala e com os vãos a mais de margin metros nas costas.
func is_well_inside(point: Vector3, margin: float) -> bool:
	var spot: Vector2 = _flat(point)

	if is_open:
		return _is_in(spot, margin)

	for door in doors:
		if door.faces(spot) and door.depth(spot, center()) <= margin:
			return false

	return Geometry2D.is_point_in_polygon(spot, outline)


## O ponto da sala mais perto de point que guarda margin metros da beira: até onde o chefe vai.
func held(point: Vector3, margin: float) -> Vector3:
	var spot: Vector2 = _flat(point)

	if _is_in(spot, margin):
		return point

	spot = _nearest(spot, inner(margin))

	return Vector3(spot.x, point.y, spot.y)


## Onde o herói para: as paredes o seguram sozinhas, e a névoa, a margin metros dela.
func barred(point: Vector3, margin: float) -> Vector3:
	var spot: Vector2 = _flat(point)

	if is_open:
		return held(point, margin)

	for door in doors:
		var depth: float = door.depth(spot, center())

		if depth < margin and door.faces(spot):
			spot += door.inward(center()) * (margin - depth)

	return Vector3(spot.x, point.y, spot.y)


## Metros do meio até a beira, no rumo way.
func reach(way: Vector2) -> float:
	var end: Vector2 = center() + way.normalized() * 1000.0
	var closest: float = INF

	for index in outline.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(
			center(), end, outline[index], outline[(index + 1) % outline.size()]
		)

		if hit != null:
			closest = minf(closest, center().distance_to(hit))

	return closest if closest < INF else 0.0


func _is_in(spot: Vector2, margin: float) -> bool:
	return Geometry2D.is_point_in_polygon(spot, inner(margin))


## O contorno encolhido margin metros.
func inner(margin: float) -> PackedVector2Array:
	if not _shrunk.has(margin):
		_shrunk[margin] = _largest(Geometry2D.offset_polygon(outline, -margin))

	return _shrunk[margin]


static func _nearest(spot: Vector2, corners: PackedVector2Array) -> Vector2:
	var best: Vector2 = spot
	var closest: float = INF

	for index in corners.size():
		var found: Vector2 = Geometry2D.get_closest_point_to_segment(
			spot, corners[index], corners[(index + 1) % corners.size()]
		)

		if spot.distance_squared_to(found) < closest:
			closest = spot.distance_squared_to(found)
			best = found

	return best


static func _largest(pieces: Array[PackedVector2Array]) -> PackedVector2Array:
	var best: PackedVector2Array = PackedVector2Array()
	var widest: float = 0.0

	for piece in pieces:
		if _area(piece) > widest:
			widest = _area(piece)
			best = piece

	return best


static func _area(corners: PackedVector2Array) -> float:
	var doubled: float = 0.0

	for index in corners.size():
		doubled += corners[index].cross(corners[(index + 1) % corners.size()])

	return absf(doubled) * 0.5


## Os quadrados de chão que se alcançam do meio sem subir barranco nem cruzar um vão.
static func _reached(ground: CaveFloor, from: Vector2, gaps: Array) -> BitMap:
	@warning_ignore("integer_division")
	var size: Vector2i = Vector2i(ground.columns, ground.heights.size() / ground.columns)
	var map: BitMap = BitMap.new()
	var first: Vector2i = Vector2i(((from - ground.corner) / ground.step).round())
	var waiting: Array[Vector2i] = [first]

	map.create(size)
	map.set_bitv(first, true)

	while not waiting.is_empty():
		var cell: Vector2i = waiting.pop_back()

		for side in NEIGHBORS:
			var next: Vector2i = cell + side

			if (
				Rect2i(Vector2i.ZERO, size).has_point(next)
				and not map.get_bitv(next)
				and _is_level(ground, cell, next)
				and not _is_barred(ground, cell, next, gaps)
			):
				map.set_bitv(next, true)
				waiting.append(next)

	return map


static func _is_level(ground: CaveFloor, one: Vector2i, other: Vector2i) -> bool:
	var heights: Vector2 = Vector2(ground.height_of(one), ground.height_of(other))

	return heights.y > CaveFloor.NO_FLOOR and absf(heights.x - heights.y) < LEDGE


static func _is_barred(ground: CaveFloor, one: Vector2i, other: Vector2i, gaps: Array) -> bool:
	var from: Vector2 = ground.corner + Vector2(one) * ground.step
	var to: Vector2 = ground.corner + Vector2(other) * ground.step

	for gap: Array in gaps:
		if Geometry2D.segment_intersects_segment(from, to, gap[0], gap[1]) != null:
			return true

	return false


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _raised(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y)
