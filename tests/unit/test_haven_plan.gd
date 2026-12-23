extends GutTest
## Os quarteirões de Glasshaven (world/wilds_haven_plan.gd): casa nenhuma cai em cima de outra, de
## rua ou do trecho feito à mão, vizinha não repete modelo, a grade das ruas feita em faixas diz o
## mesmo que a medida ponto a ponto, e as três malhas de cada casa ocupam o mesmo lugar.

const MOST_MASS_TRIANGLES: int = 260
const SAMPLES: int = 400
const CUT_BLOCK: float = 40.0

var _place: WildsPlace
var _plan: WildsHavenPlan


func before_all() -> void:
	_place = GlasshavenSite.place_among(
		WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null).clearing.pads.places
	)
	_plan = WildsHavenPlan.of(_place)


func test_houses_stand_clear_of_each_other_the_streets_and_the_handmade_street() -> void:
	var hill: Rect2 = GlasshavenSite.region()
	var clashes: int = 0
	var on_street: int = 0
	var on_hill: int = 0

	assert_gt(_plan.houses.size(), 900)

	for index in _plan.houses.size():
		var lot: WildsPlaceLot = _plan.houses[index]

		for other: WildsPlaceLot in _plan._near[Vector2i(
			(lot.center / WildsHavenPlan.LOOK_CELL).floor()
		)]:
			clashes += int(other != lot and lot.overlaps(other))

		for point in lot.outline():
			on_street += int(_plan.street_map.spot_at(point.x, point.y).x < 0.5)
			on_hill += int(hill.has_point(point))

	assert_eq(clashes, 0, "houses in houses")
	assert_eq(on_street, 0, "corners on a street")
	assert_eq(on_hill, 0, "corners on the handmade ground")


func test_every_house_faces_a_street_and_neighbors_differ() -> void:
	var astray: int = 0
	var twins: int = 0

	for index in _plan.houses.size():
		var lot: WildsPlaceLot = _plan.houses[index]
		var doorstep: Vector2 = lot.at(0.0, -3.5)

		# As do quarteirão que o trecho feito à mão corta olham para o morro dele.
		if not GlasshavenSite.region().grow(CUT_BLOCK).has_point(doorstep):
			astray += int(_plan.street_map.spot_at(doorstep.x, doorstep.y).x > 0.5)

		if index > 0 and _plan.houses[index - 1].facing == lot.facing:
			var is_near: bool = _plan.houses[index - 1].center.distance_to(lot.center) < 16.0

			twins += int(is_near and _plan.house_parts[index - 1] == _plan.house_parts[index])

	assert_eq(astray, 0, "houses with no street at the door")
	assert_eq(twins, 0, "equal neighbors")


func test_the_streets_cut_in_bands_match_the_measured_ones() -> void:
	var measured: WildsRoadMap = WildsRoadMap.measure(_plan.streets)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var core: Rect2 = _place.core().grow(-8.0)
	var worst: float = 0.0

	random.seed = 5

	for _sample in SAMPLES:
		var spot: Vector2 = (
			(core.position + core.size * Vector2(random.randf(), random.randf())).round()
		)
		var cut: float = _plan.street_map.spot_at(spot.x, spot.y).x
		var exact: float = measured.spot_at(spot.x, spot.y).x

		if not GlasshavenSite.region().grow(6.0).has_point(spot):
			worst = maxf(worst, absf(clampf(cut, -1.0, 1.0) - clampf(exact, -1.0, 1.0)))

	assert_lt(worst, 1.01, "at most the round corner of a crossing")


func test_the_three_meshes_of_a_house_fill_the_same_place() -> void:
	for part: int in WildsHavenParts.HOMES:
		var mass: ArrayMesh = WildsPlaceModels.far_mesh_of(part)
		var box: AABB = mass.get_aabb()

		@warning_ignore("integer_division")
		assert_lt(mass.get_faces().size() / 3, MOST_MASS_TRIANGLES)

		for entries: Array in [
			WildsPlaceModels.meshes_of(part), WildsPlaceModels.close_meshes_of(part)
		]:
			var drawn: AABB = entries[0][1] * (entries[0][0] as Mesh).get_aabb()

			assert_almost_eq(drawn.get_center().x, 0.0, 0.8, WildsPlaceParts.name_of(part))
			assert_almost_eq(drawn.position.z, box.position.z, 1.2, WildsPlaceParts.name_of(part))
			assert_almost_eq(drawn.end.y, box.end.y, 1.2, WildsPlaceParts.name_of(part))
			assert_almost_eq(drawn.size.x, box.size.x, 1.8, WildsPlaceParts.name_of(part))


func test_the_houses_on_the_slope_stand_on_level_ground() -> void:
	var worst: float = 0.0

	assert_eq(_place.levels.size(), 3)

	for lot in _plan.houses:
		var sill: Vector2 = lot.at(0.0, 0.0)
		var level: float = _place.floor_at(sill.x, sill.y)

		for point in lot.outline():
			var ground: float = _place.floor_at(point.x, point.y) + _place.layout.relief(point)

			worst = maxf(worst, absf(ground - level))

	assert_lt(worst, 0.05)


func test_the_yards_grow_grass_and_the_houses_do_not() -> void:
	var layout: WildsPlaceLayout = _place.layout
	var house: Vector2 = _plan.houses[0].center

	assert_true(layout.is_house_ground(house))
	assert_true(layout.lawn().has_point(house))
	assert_false(layout.is_house_ground(_place.center + Vector2(0.0, 20.0)))
	assert_lt(layout.street_distance(_place.center), 0.0, "the square is paved")
