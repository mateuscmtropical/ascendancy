class_name WildsHavenLayout
extends WildsPlaceLayout
## O chão da cidade grande com a rua de Glasshaven dentro: o miolo segue em patamares e terra
## batida, como o gerador o faz, e no trecho feito à mão ele vira o morro de relva em volta dos
## terraços (a grade de GlasshavenSite, sempre por baixo do que foi construído).

var _cell: float
var _corner: Vector2
var _columns: int
var _rows: int
var _heights: PackedFloat32Array
var _region: Rect2 = GlasshavenSite.region()


func _init(of_place: WildsPlace) -> void:
	var ground: Dictionary = GlasshavenSite.document()["ground"]

	super(of_place, Vector2.DOWN)
	_cell = ground["cell"]
	_columns = ground["columns"]
	_heights = PackedFloat32Array(ground["heights"])
	@warning_ignore("integer_division")
	_rows = _heights.size() / _columns
	# A primeira linha da grade é a do sul; no mundo o z cresce para o sul.
	_corner = GlasshavenSite.GATE + Vector2(ground["west"], -ground["south"])


## O gerador de quarteirão não toca neste retângulo.
func keeps_clear(area: Rect2) -> bool:
	return _region.intersects(area)


## O ponto está na linha do muro novo.
func has_own_wall_at(point: Vector2) -> bool:
	var spot: Vector2 = GlasshavenSite.to_local(point)

	return absf(spot.x) < GlasshavenSite.WALL_HALF and absf(spot.y) < WildsPlaceTown.WALL_LANE


func relief(spot: Vector2) -> float:
	var at_cell: Vector2 = Vector2(spot.x - _corner.x, _corner.y - spot.y) / _cell
	var first: Vector2i = Vector2i(at_cell.floor())
	var share: Vector2 = at_cell - Vector2(first)

	if first.x < 0 or first.y < 0 or first.x >= _columns - 1 or first.y >= _rows - 1:
		return 0.0

	return lerpf(
		lerpf(_height_of(first), _height_of(first + Vector2i.RIGHT), share.x),
		lerpf(_height_of(first + Vector2i.DOWN), _height_of(first + Vector2i.ONE), share.x),
		share.y
	)


func lawn() -> Rect2:
	return _region


func earth_share(spot: Vector2) -> float:
	var away: float = place.distance_to_earth(spot.x, spot.y)
	var out: float = WildsPlace.distance_to_rect(_region, spot.x, spot.y)

	return (
		(1.0 - smoothstep(0.0, place.earth_fade, away))
		* smoothstep(0.0, GlasshavenSite.GRASS_FADE, out)
	)


func is_house_ground(spot: Vector2) -> bool:
	return not _region.has_point(spot)


func is_solid_area(area: Rect2) -> bool:
	return not _region.intersects(area)


func _height_of(cell: Vector2i) -> float:
	return _heights[cell.y * _columns + cell.x]
