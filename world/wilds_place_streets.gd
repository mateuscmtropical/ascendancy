class_name WildsPlaceStreets
extends WildsRoads
## As ruas de um lugar do plano do andar (vila, cidade): trechos retos de largura constante e
## largos redondos (trecho de comprimento zero). Calçada é pedra; a ruela é terra com sulcos de
## roda, como a estrada do campo. Vira a grade que o shader do chão pinta (WildsRoadMap) e a
## relva e as plantas leem. Só dados: depois de pronta, lê-se de qualquer thread.

## Metros corridos que o WildsRoadMap guarda: 0 = pedra na rua toda; na ruela, um número depois do
## fim das lajes e do começo do fio de capim (WildsRoadside.STRIP_FROM).
const PAVED_ALONG: float = 0.0
const LANE_ALONG: float = 60.0
## Trilha de gente a pé: terra, mas antes do começo do fio de capim e longe dos sulcos de roda.
const PATH_ALONG: float = 30.0
const PATH_ASIDE: float = 9.0

## De cada trecho, os metros corridos que dizem o piso dele.
var _along: PackedFloat32Array = PackedFloat32Array()


## Rua de `points` (x, z do mundo), com `half_width` metros para cada lado do meio.
func add_street(points: PackedVector2Array, half_width: float, is_paved: bool) -> void:
	for index in points.size() - 1:
		_add_stretch(
			points[index], points[index + 1], half_width, PAVED_ALONG if is_paved else LANE_ALONG
		)


## Largo redondo calçado.
func add_square(center: Vector2, radius: float) -> void:
	_add_stretch(center, center, radius, PAVED_ALONG)


## Trilha de terra pisada; from e to iguais fazem uma roda.
func add_path(from: Vector2, to: Vector2, half_width: float) -> void:
	_add_stretch(from, to, half_width, PATH_ALONG)


## Como a da estrada, mas o que correu desde a boca diz só o piso: pedra ou terra.
func measure(point: Vector2, segment: int) -> Vector3:
	var spot: Vector3 = super.measure(point, segment)

	return Vector3(spot.x, PATH_ASIDE if _along[segment] == PATH_ALONG else spot.y, _along[segment])


func _add_stretch(from: Vector2, to: Vector2, half_width: float, along: float) -> void:
	var box: Rect2

	_from.append(from)
	_to.append(to)
	_half_from.append(half_width)
	_half_to.append(half_width)
	_fade_from.append(1.0)
	_fade_to.append(1.0)
	_along_from.append(0.0)
	_along.append(along)
	box = segment_bounds(_from.size() - 1)
	_road_ranges.append(Vector2i(_from.size() - 1, 1))
	_road_bounds.append(box)
	_bounds = _bounds.merge(box) if _has_roads else box
	_has_roads = true
