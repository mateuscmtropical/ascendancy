extends GutTest
## As estradas do andar: ligam os lugares do plano, o chão fica plano debaixo delas, nenhuma árvore
## nasce em cima e só valem na semente em que foram medidas.

const SAMPLE_EVERY: float = 40.0
## A estrada chega até a porta dos lugares: daqui para dentro é a rua deles.
const DOOR_REACH: float = 90.0
const STEEPEST: float = 0.24
## Entre dois passos de STRIDE metros na pista, o chão não salta mais que isto (era 3,5 m onde a
## estrada de Westfold chega à parada).
const STRIDE: float = 4.0
const TALLEST_STEP: float = 1.1
## A trilha da caverna do morro sobe a serra: a ladeira dela, no mesmo passo.
const HILL_TRACK: String = "Woods Track"
const HILL_STEP: float = 2.6
const DEEPEST_FORD: float = 0.5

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

		# O templo fica na ilha: quem leva lá é o elo afundado do Grande Lago.
		if place.boss_id == &"mini_island":
			continue

		assert_lt(nearest, DOOR_REACH, "%s a %d m da estrada" % [place.kind, nearest])


func test_the_middle_of_each_road_is_road_and_the_field_is_not() -> void:
	for road in _trails.roads:
		for spot in _along(road["points"]):
			# Na ponte o piso é o tabuleiro: a pintura do chão fica no fundo da garganta.
			var is_road: bool = (
				_trails.is_on_trail(spot.x, spot.y, 0.5)
				or not is_nan(ArchesGround.deck_at(spot.x, spot.y))
			)

			assert_true(is_road, "%s em %s" % [road["name"], spot])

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


func test_no_road_has_a_step_where_it_meets_another() -> void:
	var worst: float = 0.0
	var where: Vector2 = Vector2.ZERO

	for road in _trails.roads:
		var is_hill: bool = road["name"] == HILL_TRACK

		for spot in _strides(road["points"]):
			var step: float = (
				_tallest_step_round(spot) * (TALLEST_STEP / HILL_STEP if is_hill else 1.0)
			)

			if step > worst:
				worst = step
				where = spot

	assert_lt(worst, TALLEST_STEP, "degrau em %s" % where)


func test_every_ford_is_shallow_enough_to_walk() -> void:
	var deepest: float = 0.0
	var where: Vector2 = Vector2.ZERO
	var fords: int = 0

	for road in _trails.roads:
		for spot in _strides(road["points"]):
			# Na garganta e nos rios fundos a estrada passa na ponte, por cima do rio.
			if ArchesGround.is_in_gorge(spot.x, spot.y) or RoadBridges.is_over(spot.x, spot.y):
				continue

			var depth: float = (
				_terrain.rivers.water_level(spot) - _terrain.height_at(spot.x, spot.y)
			)

			fords += int(depth > 0.0)

			if depth > deepest:
				deepest = depth
				where = spot

	assert_gt(fords, 0, "o andar tem travessia a vau")
	assert_lt(deepest, DEEPEST_FORD, "água em %s" % where)


func _strides(points: PackedVector2Array) -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	var found: PackedVector2Array = PackedVector2Array()

	for point in points:
		curve.add_point(point)

	for index in int(curve.get_baked_length() / STRIDE):
		found.append(curve.sample_baked(index * STRIDE))

	return found


func _tallest_step_round(spot: Vector2) -> float:
	var here: float = _trails.level_at(spot.x, spot.y)
	var worst: float = 0.0

	for heading: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var ahead: Vector2 = spot + heading * STRIDE

		if _trails.edge_at(ahead.x, ahead.y) < 1.0:
			worst = maxf(worst, absf(_trails.level_at(ahead.x, ahead.y) - here))

	return worst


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
