extends GutTest
## As estradas do andar: ligam os lugares do plano, o chão fica plano debaixo delas, nenhuma árvore
## nasce em cima e só valem na semente em que foram medidas.

const SAMPLE_EVERY: float = 40.0
## A estrada chega até a porta dos lugares: daqui para dentro é a rua deles.
const DOOR_REACH: float = 90.0
const STEEPEST: float = 0.24

var _terrain: WildsTerrain
var _trails: WildsTrails


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_trails = _terrain.clearing.trails


func test_the_roads_belong_to_the_seed_they_were_measured_on() -> void:
	assert_not_null(_trails)
	assert_null(WildsTrails.of_floor(1, Wilds.DEFAULT_SEED + 1))
	assert_null(WildsTrails.of_floor(2, Wilds.DEFAULT_SEED), "o andar 2 ainda não tem estradas")


func test_every_place_of_the_plan_is_reached_by_a_road() -> void:
	for place: WildsPlace in _terrain.clearing.pads.places:
		var nearest: float = _nearest_road_to(place)

		assert_lt(nearest, DOOR_REACH, "%s a %d m da estrada" % [place.kind, nearest])


func test_the_middle_of_each_road_is_road_and_the_field_is_not() -> void:
	for road in _trails.roads:
		for spot in _along(road["points"]):
			assert_true(_trails.is_on_trail(spot.x, spot.y, 0.5), "%s em %s" % [road["name"], spot])

	assert_false(_trails.is_on_trail(1000.0, 3900.0, 8.0), "campo sem estrada")


func test_a_road_never_climbs_too_steep_to_walk() -> void:
	var points: PackedVector2Array = _trails.points_of(OldBarrow.ROAD_NAME)
	var steepest: float = 0.0

	for spot in _along(points):
		var ahead: Vector2 = spot + Vector2(6.0, 0.0)
		var rise: float = absf(
			_trails.level_at(ahead.x, ahead.y) - _trails.level_at(spot.x, spot.y)
		)

		if _trails.edge_at(ahead.x, ahead.y) < 0.0:
			steepest = maxf(steepest, rise / 6.0)

	assert_lt(steepest, STEEPEST)


func test_no_tree_grows_where_old_barrow_passes() -> void:
	var seen: int = 0

	for spot in _along(_trails.points_of(OldBarrow.ROAD_NAME)):
		var heading: Vector2 = Vector2.from_angle(seen * 1.7) * 12.0

		seen += 1
		assert_true(_trails.is_on_trail(spot.x, spot.y, WildsTrails.TALL_MARGIN))
		assert_true(
			(
				_trails.is_on_trail(spot.x + heading.x, spot.y + heading.y, WildsTrails.TALL_MARGIN)
				or _trails.edge_at(spot.x + heading.x, spot.y + heading.y) > 9.0
			),
			"folga do casco em %s" % spot
		)


func _nearest_road_to(place: WildsPlace) -> float:
	var nearest: float = INF

	for road in _trails.roads:
		for spot: Vector2 in road["points"]:
			nearest = minf(nearest, place.distance_to_core(spot.x, spot.y))

	return nearest


static func _along(points: PackedVector2Array) -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	var found: PackedVector2Array = PackedVector2Array()

	for point in points:
		curve.add_point(point)

	for index in int(curve.get_baked_length() / SAMPLE_EVERY):
		found.append(curve.sample_baked(index * SAMPLE_EVERY))

	return found
