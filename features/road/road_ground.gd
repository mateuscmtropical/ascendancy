class_name RoadGround
extends RefCounted
## O chão à volta das estradas para quem vive nelas: altura, água, e onde há um pedaço plano, seco e
## livre para um acampamento ou um encontro.

## As voltas do pedaço que se medem, e o desnível que ainda serve.
const RING_STEPS: int = 8
const MOST_SLOPE: float = 0.22
const CLEAR_OF_PLACES: float = 40.0
const OUTS: Array[float] = [7.0, 10.0, 13.0, 17.0]
## Metros que um encontro se afasta de uma árvore que nasceu no lugar dele.
const NUDGES: Array[float] = [0.0, 2.5, 5.0, 8.0]
const SHIFTS: Array[float] = [0.0, 14.0, -14.0, 28.0, -28.0]

## Vetores exatamente iguais aos do teste de oito pontos; não dependem do lugar.
static var _ring: PackedVector2Array = _ring_directions()


var height: Callable
var is_water: Callable
## (leste, sul, raio) -> troncos e pedras de pé por ali, nos pedaços já carregados.
var obstacles: Callable = Callable()
var trails: WildsTrails
var places: Array[WildsPlace] = []


static func _ring_directions() -> PackedVector2Array:
	var directions := PackedVector2Array()
	for step in RING_STEPS:
		directions.append(Vector2.from_angle(TAU * step / RING_STEPS))
	return directions


func at(spot: Vector2) -> Vector3:
	return Vector3(spot.x, height.call(spot.x, spot.y), spot.y)


## Plano, seco e longe de casa, num raio de `radius`.
func is_good(spot: Vector2, radius: float) -> bool:
	var middle: float = height.call(spot.x, spot.y)

	if is_water.call(spot.x, spot.y) or is_near_place(spot):
		return false

	for step in RING_STEPS:
		var edge: Vector2 = spot + _ring[step] * radius

		if is_water.call(edge.x, edge.y):
			return false

		if absf(height.call(edge.x, edge.y) - middle) > radius * MOST_SLOPE:
			return false

	return true


## O ponto mais perto de `spot` sem tronco nem pedra no raio. As plantas saem da semente: dá o
## mesmo para todo jogador, e onde o chão ainda não carregou fica o próprio ponto.
func clear_spot(spot: Vector2, radius: float) -> Vector2:
	for away in NUDGES:
		for step in RING_STEPS if away > 0.0 else 1:
			var tried: Vector2 = spot + _ring[step] * away

			if not is_wooded(tried, radius) and (away == 0.0 or _is_off_road(tried, radius)):
				return tried

	return spot


func is_wooded(spot: Vector2, radius: float) -> bool:
	return obstacles.is_valid() and not obstacles.call(spot.x, spot.y, radius).is_empty()


func _is_off_road(spot: Vector2, radius: float) -> bool:
	var is_clear: bool = trails == null or trails.edge_at(spot.x, spot.y) > radius

	return is_clear and not RoadsidePlan.is_near(spot, radius) and is_good(spot, radius)


func is_near_place(spot: Vector2) -> bool:
	for place in places:
		if place.distance_to_core(spot.x, spot.y) < CLEAR_OF_PLACES:
			return true
	return false


## Um pedaço bom ao lado da estrada, perto de `travelled`: Vector3(leste, sul, metros da estrada),
## ou INF se não há.
func beside_road(line: RoadLine, travelled: float, radius: float) -> Vector3:
	for shift in SHIFTS:
		var along: float = clampf(travelled + shift, 0.0, line.length)
		for out in OUTS:
			for side: float in [1.0, -1.0]:
				var spot: Vector2 = line.beside(along, (line.half + out) * side)

				if _is_off_road(spot, radius):
					return Vector3(spot.x, spot.y, along)

	return Vector3.INF
