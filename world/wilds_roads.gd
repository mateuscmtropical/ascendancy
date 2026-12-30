class_name WildsRoads
extends RefCounted
## Estradas de terra que saem das aberturas dos muros da vila e serpenteiam pelo mundo gerado.
## Cada estrada é uma polilinha suavizada por corte de quinas, com largura maior na boca da avenida
## (para casar com a pista da cidade), largura constante no campo e ponta distal esfumada na relva.
## Quem pinta a pista é o shader do chão, pela grade do WildsRoadMap; os pedaços marcam
## `chunk.roads` e impedem o nascimento de flora sobre ela.

const ROAD_HALF_WIDTH: float = 3.0
const AVENUE_GATE_HALF_WIDTH: float = 8.6
const FARM_GATE_HALF_WIDTH: float = 2.4
const GATE_TAPER_LENGTH: float = 24.0
const END_FADE_LENGTH: float = 20.0
const EDGE_BLEND_WIDTH: float = 2.0
## O caminho começa a contar daqui: passa das lajes da boca (paving_until no shader do chão).
const FOOTPATH_ALONG: float = 40.0
## Participação mínima de estrada no vértice para o WildsGrass não plantar grama ali.
const GRASS_THRESHOLD: float = 0.25
const SMOOTH_PASSES: int = 2
## Abertura oeste da avenida principal (AVENUE_Z = -66..-48, centro z = -57) saindo para oeste.
const WEST_AVENUE_POINTS: PackedVector2Array = [
	Vector2(-102.0, -57.0),
	Vector2(-118.0, -57.0),
	Vector2(-145.0, -53.0),
	Vector2(-180.0, -45.0),
	Vector2(-215.0, -50.0),
	Vector2(-255.0, -64.0),
	Vector2(-295.0, -58.0),
	Vector2(-330.0, -48.0),
]
## Abertura leste da avenida principal (z = -57), contornando ao norte a cerca da fazenda (z = -46).
const EAST_AVENUE_POINTS: PackedVector2Array = [
	Vector2(102.0, -57.0),
	Vector2(118.0, -57.5),
	Vector2(145.0, -62.0),
	Vector2(180.0, -70.0),
	Vector2(215.0, -64.0),
	Vector2(255.0, -54.0),
	Vector2(295.0, -62.0),
	Vector2(330.0, -72.0),
]
## Continuação da estradinha da fazenda a partir do vão da cerca leste (x = 150, z = 0,4),
## contornando ao sul o BlastGround das ruínas (z = 24) e seguindo para leste no mundo aberto.
const FARM_GATE_POINTS: PackedVector2Array = [
	Vector2(148.5, 0.4),
	Vector2(156.0, 1.5),
	Vector2(165.0, 12.0),
	Vector2(172.0, 26.0),
	Vector2(184.0, 31.5),
	Vector2(212.0, 31.5),
	Vector2(236.0, 24.0),
	Vector2(270.0, 14.0),
	Vector2(310.0, 22.0),
	Vector2(355.0, 12.0),
	Vector2(395.0, 20.0),
]

var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _half_from: PackedFloat32Array = PackedFloat32Array()
var _half_to: PackedFloat32Array = PackedFloat32Array()
var _fade_from: PackedFloat32Array = PackedFloat32Array()
var _fade_to: PackedFloat32Array = PackedFloat32Array()
var _along_from: PackedFloat32Array = PackedFloat32Array()
var _road_ranges: Array[Vector2i] = []
var _road_bounds: Array[Rect2] = []
var _bounds: Rect2 = Rect2()
var _has_roads: bool = false


## As três estradas que saem das aberturas da vila inicial (avenida oeste, avenida leste, fazenda) e
## os caminhos que dão a volta nela por fora do muro.
static func hub_default() -> WildsRoads:
	var roads: WildsRoads = WildsRoads.new()

	roads.add_road(WEST_AVENUE_POINTS, AVENUE_GATE_HALF_WIDTH)
	roads.add_road(EAST_AVENUE_POINTS, AVENUE_GATE_HALF_WIDTH)
	roads.add_road(FARM_GATE_POINTS, FARM_GATE_HALF_WIDTH)
	TownOutskirts.add_paths(roads)

	return roads


## Adiciona uma estrada suavizada a partir dos pontos de controle (em coordenadas x, z do mundo).
func add_road(
	control_points: PackedVector2Array, start_half_width: float = ROAD_HALF_WIDTH
) -> void:
	var smoothed: PackedVector2Array = _smooth_polyline(control_points)
	var distances: PackedFloat32Array = _cumulative_lengths(smoothed)
	var total_length: float = distances[distances.size() - 1]
	var first_segment: int = _from.size()
	var segment_count: int = smoothed.size() - 1
	var pad: float = maxf(start_half_width, ROAD_HALF_WIDTH) + EDGE_BLEND_WIDTH
	var road_box: Rect2 = _polyline_bounds(smoothed, pad)

	for step in segment_count:
		var start_along: float = distances[step]
		var end_along: float = distances[step + 1]

		_from.append(smoothed[step])
		_to.append(smoothed[step + 1])
		_half_from.append(_width_at(start_along, start_half_width))
		_half_to.append(_width_at(end_along, start_half_width))
		_fade_from.append(_end_fade_at(start_along, total_length))
		_fade_to.append(_end_fade_at(end_along, total_length))
		_along_from.append(start_along)

	_road_ranges.append(Vector2i(first_segment, segment_count))
	_road_bounds.append(road_box)
	_bounds = road_box if not _has_roads else _bounds.merge(road_box)
	_has_roads = true


## Caminho a pé: a mesma largura do começo ao fim, de terra desde o primeiro passo.
func add_footpath(control_points: PackedVector2Array, half_width: float) -> void:
	var first: int = _from.size()

	add_road(control_points, half_width)

	for segment in range(first, _from.size()):
		_half_from[segment] = half_width
		_half_to[segment] = half_width
		_fade_to[segment] = 1.0
		_fade_from[segment] = 1.0
		_along_from[segment] += FOOTPATH_ALONG


## 0 fora da estrada, 1 no miolo da pista, transição suave nas bordas e na ponta final.
func share_at(x: float, z: float) -> float:
	var point: Vector2 = Vector2(x, z)
	var best: float = 0.0

	if not _has_roads or not _bounds.has_point(point):
		return 0.0

	for road_index in _road_bounds.size():
		if not _road_bounds[road_index].has_point(point):
			continue

		best = maxf(best, _road_share(point, road_index))

	return best


## Verdadeiro quando o ponto cai sobre a estrada (ou dentro da folga `extra_margin` ao redor).
func is_on_road(x: float, z: float, extra_margin: float = 0.0) -> bool:
	var point: Vector2 = Vector2(x, z)
	var expanded_bounds: Rect2 = _bounds.grow(extra_margin)

	if not _has_roads or not expanded_bounds.has_point(point):
		return false

	for road_index in _road_bounds.size():
		var road_box: Rect2 = _road_bounds[road_index].grow(extra_margin)

		if not road_box.has_point(point):
			continue

		if _hits_road(point, road_index, extra_margin):
			return true

	return false


func road_count() -> int:
	return _road_ranges.size()


func segment_count() -> int:
	return _from.size()


func bounds() -> Rect2:
	return _bounds


## A pista inteira do trecho.
func segment_bounds(segment: int) -> Rect2:
	var middle: Rect2 = Rect2(_from[segment], Vector2.ZERO).expand(_to[segment])

	return middle.grow(maxf(_half_from[segment], _half_to[segment]))


## Do ponto ao trecho: metros até a borda da pista (negativo dentro), metros do meio para o lado
## direito de quem sai da vila e metros corridos desde a boca. A pista some estreitando na ponta.
func measure(point: Vector2, segment: int) -> Vector3:
	var spot: Vector2 = _spot_on_segment(point, segment)
	var along: Vector2 = _to[segment] - _from[segment]
	var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)
	var end_fade: float = lerpf(_fade_from[segment], _fade_to[segment], spot.y)
	var side: float = signf(along.cross(point - _from[segment]))

	return Vector3(
		spot.x - half_width * end_fade,
		spot.x * side,
		_along_from[segment] + along.length() * spot.y
	)


func _road_share(point: Vector2, road_index: int) -> float:
	var span: Vector2i = _road_ranges[road_index]
	var best: float = 0.0

	for offset in span.y:
		var segment: int = span.x + offset
		var spot: Vector2 = _spot_on_segment(point, segment)
		var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)
		var end_fade: float = lerpf(_fade_from[segment], _fade_to[segment], spot.y)
		var across: float = 1.0 - smoothstep(half_width, half_width + EDGE_BLEND_WIDTH, spot.x)

		best = maxf(best, across * end_fade)

	return best


func _hits_road(point: Vector2, road_index: int, extra_margin: float) -> bool:
	var span: Vector2i = _road_ranges[road_index]

	for offset in span.y:
		var segment: int = span.x + offset
		var spot: Vector2 = _spot_on_segment(point, segment)
		var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)
		var end_fade: float = lerpf(_fade_from[segment], _fade_to[segment], spot.y)
		var reach: float = half_width + EDGE_BLEND_WIDTH * 0.5 + extra_margin

		if end_fade > GRASS_THRESHOLD and spot.x <= reach:
			return true

	return false


## x = distância do ponto ao trecho, y = posição ao longo dele (0 a 1).
func _spot_on_segment(point: Vector2, segment: int) -> Vector2:
	var start: Vector2 = _from[segment]
	var along: Vector2 = _to[segment] - start
	var length_squared: float = along.length_squared()
	var share: float = 0.0

	if length_squared > 0.0:
		share = clampf((point - start).dot(along) / length_squared, 0.0, 1.0)

	return Vector2(point.distance_to(start + along * share), share)


static func _width_at(along: float, start_half_width: float) -> float:
	var taper: float = smoothstep(0.0, GATE_TAPER_LENGTH, along)

	return lerpf(start_half_width, ROAD_HALF_WIDTH, taper)


static func _end_fade_at(along: float, total_length: float) -> float:
	var remaining: float = total_length - along

	return smoothstep(0.0, END_FADE_LENGTH, remaining)


static func _smooth_polyline(points: PackedVector2Array) -> PackedVector2Array:
	var current: PackedVector2Array = points

	for _pass in SMOOTH_PASSES:
		current = _chaikin_step(current)

	return current


static func _chaikin_step(points: PackedVector2Array) -> PackedVector2Array:
	var refined: PackedVector2Array = PackedVector2Array()
	var last: int = points.size() - 1

	refined.append(points[0])

	for index in last:
		var first: Vector2 = points[index]
		var second: Vector2 = points[index + 1]

		refined.append(first.lerp(second, 0.25))
		refined.append(first.lerp(second, 0.75))

	refined.append(points[last])

	return refined


static func _cumulative_lengths(points: PackedVector2Array) -> PackedFloat32Array:
	var lengths: PackedFloat32Array = PackedFloat32Array()
	var total: float = 0.0

	lengths.append(0.0)

	for index in range(1, points.size()):
		total += points[index - 1].distance_to(points[index])
		lengths.append(total)

	return lengths


static func _polyline_bounds(points: PackedVector2Array, pad: float) -> Rect2:
	var low: Vector2 = points[0]
	var high: Vector2 = points[0]

	for index in range(1, points.size()):
		low = low.min(points[index])
		high = high.max(points[index])

	return Rect2(low - Vector2.ONE * pad, high - low + Vector2.ONE * (pad * 2.0))
