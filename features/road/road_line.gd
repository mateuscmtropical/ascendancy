class_name RoadLine
extends RefCounted
## Uma estrada do andar (WildsTrails.roads) como linha: o ponto, o rumo e a beira a tantos metros do
## começo dela.

const BAKE_STEP: float = 4.0
const HEADING_REACH: float = 5.0

var name: String
var kind: String
## Meia largura da pista.
var half: float
var length: float = 0.0

var _curve: Curve2D = Curve2D.new()
var _bounds: Rect2


func _init(road: Dictionary) -> void:
	name = road["name"]
	kind = road["kind"]
	half = road["half"]
	_curve.bake_interval = BAKE_STEP

	for point: Vector2 in road["points"]:
		if _curve.point_count == 0:
			_bounds = Rect2(point, Vector2.ZERO)
		else:
			_bounds = _bounds.expand(point)

		_curve.add_point(point)

	length = _curve.get_baked_length()


static func all_of(trails: WildsTrails) -> Array[RoadLine]:
	var lines: Array[RoadLine] = []

	for road in trails.roads:
		lines.append(RoadLine.new(road))

	return lines


func point_at(travelled: float) -> Vector2:
	return _curve.sample_baked(clampf(travelled, 0.0, length))


func heading_at(travelled: float) -> Vector2:
	var way: Vector2 = point_at(travelled + HEADING_REACH) - point_at(travelled - HEADING_REACH)

	return way.normalized() if way != Vector2.ZERO else Vector2.RIGHT


## O ponto a `aside` metros do meio da pista, para a direita de quem segue a linha.
func beside(travelled: float, aside: float) -> Vector2:
	return point_at(travelled) - heading_at(travelled).orthogonal() * aside


## Os trechos são retos entre os pontos do plano (sem alças); fora desta caixa não há estrada.
## Uma célula de folga cobre também o arredondamento da curva cozida.
func could_reach(spot: Vector2, reach: float) -> bool:
	return _bounds.grow(reach + BAKE_STEP).has_point(spot)


## Metros do começo ao ponto da linha mais perto de spot.
func nearest(spot: Vector2) -> float:
	return _curve.get_closest_offset(spot)
