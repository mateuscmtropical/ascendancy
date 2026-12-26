class_name BarrowRoad
extends RefCounted
## O laço por onde a Old Barrow anda, medido em metros desde a parada de casa.

const BAKE_STEP: float = 2.0
## Quanto olha para a frente e para trás para saber o rumo.
const HEADING_REACH: float = 1.5

var length: float = 0.0
## As paradas na ordem do laço, a primeira do plano na frente: {name, travelled}.
var halts: Array[Dictionary] = []

var _curve: Curve2D = Curve2D.new()
## Onde fica a parada de casa na curva.
var _home: float = 0.0


## halts_in vem do plano das estradas: {name, x, z}, a de casa primeiro.
func _init(points: PackedVector2Array, halts_in: Array) -> void:
	_curve.bake_interval = BAKE_STEP

	for point in points:
		_curve.add_point(point)

	length = _curve.get_baked_length()
	_home = _curve.get_closest_offset(_spot_of(halts_in[0]))

	for halt: Dictionary in halts_in:
		var offset: float = _curve.get_closest_offset(_spot_of(halt))

		halts.append({"name": halt["name"], "travelled": fposmod(offset - _home, length)})

	halts[0]["travelled"] = 0.0
	halts.sort_custom(
		func(first: Dictionary, second: Dictionary) -> bool:
			return first["travelled"] < second["travelled"]
	)


## O meio da pista (x, z) a tantos metros da parada de casa.
func point_at(travelled: float) -> Vector2:
	return _curve.sample_baked(fposmod(_home + travelled, length))


## O rumo ali, na conta do reach em volta.
func heading_at(travelled: float, reach: float = HEADING_REACH) -> Vector2:
	return (point_at(travelled + reach) - point_at(travelled - reach)).normalized()


static func _spot_of(halt: Dictionary) -> Vector2:
	return Vector2(halt["x"], halt["z"])
