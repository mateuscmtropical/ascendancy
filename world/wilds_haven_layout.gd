class_name WildsHavenLayout
extends WildsPlaceLayout
## O chão da cidade grande com a rua de Glasshaven dentro: o miolo é gramado com as ruas e os
## quarteirões de WildsHavenPlan, e no trecho feito à mão ele vira o morro de relva em volta dos
## terraços (a grade de GlasshavenSite, sempre por baixo do que foi construído).

## As duas ladeiras entre os patamares da cidade: compridas, para as casas subirem por elas, e
## longe do trecho feito à mão e do largo. Números do Claude.
const LEVELS: int = 3
const HILL_RAMP: float = 120.0
const HILL_RAMP_MIDDLE: float = 140.0
## Metros fora da parede em que o chão nivelado da casa volta à ladeira.
const PAD: Vector2 = Vector2(0.6, 2.6)

var _cell: float
var _corner: Vector2
var _columns: int
var _rows: int
var _heights: PackedFloat32Array
var _region: Rect2 = GlasshavenSite.region()
var _plan: WildsHavenPlan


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
	_plan = WildsHavenPlan.of(of_place)
	streets = _plan.streets
	street_map = _plan.street_map
	houses = _plan.houses
	house_parts = _plan.house_parts

	if of_place.levels.size() == LEVELS:
		of_place.ramp = HILL_RAMP
		of_place.ramp_shift = HILL_RAMP_MIDDLE - of_place.core_half / LEVELS


## Os quarteirões, no pedaço. A casa fica na altura da soleira dela, com o chão nivelado em volta
## (relief); a loja que cairia na ladeira não se constrói.
func fill(sink: WildsPlaceSink) -> void:
	sink.chunk.street_map = street_map

	for piece: Array in _plan.pieces_in(sink.chunk.coords):
		if WildsHavenParts.HOMES.has(piece[0]):
			sink.put(piece[0], piece[1], piece[2])
		elif WildsPlaceParts.is_house(piece[0]):
			sink.put_house(piece[0], piece[1], piece[2])
		else:
			sink.put_planned(piece)


## O ponto está na linha do muro novo.
func has_own_wall_at(point: Vector2) -> bool:
	var spot: Vector2 = GlasshavenSite.to_local(point)

	return absf(spot.x) < GlasshavenSite.WALL_HALF and absf(spot.y) < WildsPlaceTown.WALL_LANE


func relief(spot: Vector2) -> float:
	var at_cell: Vector2 = Vector2(spot.x - _corner.x, _corner.y - spot.y) / _cell
	var first: Vector2i = Vector2i(at_cell.floor())
	var share: Vector2 = at_cell - Vector2(first)

	if first.x < 0 or first.y < 0 or first.x >= _columns - 1 or first.y >= _rows - 1:
		return _levelled_by_house(spot)

	return lerpf(
		lerpf(_height_of(first), _height_of(first + Vector2i.RIGHT), share.x),
		lerpf(_height_of(first + Vector2i.DOWN), _height_of(first + Vector2i.ONE), share.x),
		share.y
	)


func house_distance(spot: Vector2) -> float:
	return _plan.house_distance(spot)


## O chão em volta da casa fica na altura da soleira dela; nada onde a cidade já é plana.
func _levelled_by_house(spot: Vector2) -> float:
	var lot: WildsPlaceLot = _plan.house_near(spot)
	var here: float
	var doorstep: Vector2

	if lot == null:
		return 0.0

	here = place.floor_at(spot.x, spot.y)
	doorstep = lot.at(0.0, 0.0)

	return (
		(place.floor_at(doorstep.x, doorstep.y) - here)
		* (1.0 - smoothstep(PAD.x, PAD.y, lot.distance_to(spot)))
	)


func _height_of(cell: Vector2i) -> float:
	return _heights[cell.y * _columns + cell.x]
