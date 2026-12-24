extends GutTest
## Os quarteirões de Glasshaven (world/wilds_haven_plan.gd): casa nenhuma cai em cima de outra, de
## rua ou do trecho feito à mão, vizinha não repete modelo, a grade das ruas feita em faixas diz o
## mesmo que a medida ponto a ponto, e as três malhas de cada casa ocupam o mesmo lugar.

const MOST_MASS_TRIANGLES: int = 260
const SAMPLES: int = 400
## Quanto o balcão pode avançar sobre a calçada.
const MOST_COUNTER: float = 0.6
const CUT_BLOCK: float = 40.0
## O toldo da loja chega a isto do meio dela.
const AWNING: float = 1.7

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
	var on_street: Array[Vector3] = []
	var gate: Vector3 = Vector3(GlasshavenSite.GATE.x, 0.0, GlasshavenSite.GATE.y)
	var on_hill: int = 0

	assert_gt(_plan.houses.size(), 900)

	for index in _plan.houses.size():
		var lot: WildsPlaceLot = _plan.houses[index]

		for near: int in _plan._near[Vector2i((lot.center / WildsHavenPlan.LOOK_CELL).floor())]:
			clashes += int(near != index and lot.overlaps(_plan.houses[near]))

		for point in lot.outline():
			var ground: Vector3 = _plan.street_map.spot_at(point.x, point.y)

			if ground.x < 0.5:
				on_street.append(Vector3(point.x, ground.x, point.y) - gate)
			on_hill += int(hill.has_point(point))

	assert_eq(clashes, 0, "houses in houses")
	assert_eq(on_street.size(), 0, "corners on a street %s" % [on_street.slice(0, 6)])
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
	var where: String = ""

	random.seed = 5

	for _sample in SAMPLES:
		var spot: Vector2 = (
			(core.position + core.size * Vector2(random.randf(), random.randf())).round()
		)
		var laid: Vector3 = _plan.street_map.spot_at(spot.x, spot.y)
		var cut: float = laid.x
		var exact: float = measured.spot_at(spot.x, spot.y).x
		# A beira pisada só existe na grade (WildsHavenStreets.add_verge).
		var is_verge: bool = laid.z != WildsPlaceStreets.PAVED_ALONG and cut < exact

		if not is_verge and not GlasshavenSite.region().grow(6.0).has_point(spot):
			var apart: float = absf(clampf(cut, -1.0, 1.0) - clampf(exact, -1.0, 1.0))

			if apart > worst:
				worst = apart
				where = "%s: %s, %s" % [spot - GlasshavenSite.GATE, laid, exact]

	assert_lt(worst, 1.01, "at most the round corner of a crossing, %s" % where)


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


func test_the_avenues_have_shops_that_leave_the_street_and_the_doors_free() -> void:
	var trades: Dictionary[int, int] = {}
	var on_street: int = 0
	var adrift: int = 0

	for pieces: Array in _plan._pieces.values():
		for piece: Array in pieces:
			if not WildsHavenParts.SHOPS.has(piece[0]):
				continue

			var spot: Vector2 = piece[1]
			var out: Vector3 = Basis(Vector3.UP, piece[2]) * Vector3.BACK
			var front: Vector2 = spot + Vector2(out.x, out.z) * WildsHavenParts.SHOP_BOX.z * 0.5
			var wall: Vector2 = spot - Vector2(out.x, out.z) * (WildsHavenParts.SHOP_BACK + 0.1)
			var house: WildsPlaceLot = _plan.house_near(wall)

			trades[piece[0]] = trades.get(piece[0], 0) + 1
			on_street += int(_plan.street_map.spot_at(front.x, front.y).x < -MOST_COUNTER)
			adrift += int(house == null or house.distance_to(wall) > 0.05)

	assert_eq(trades.size(), WildsHavenParts.SHOPS.size(), "every trade is there")
	assert_gt(trades.values().reduce(func(sum: int, more: int) -> int: return sum + more, 0), 40)
	assert_eq(on_street, 0, "counters out in the street")
	assert_eq(adrift, 0, "shops with no house behind")


func test_the_avenue_lamps_shine_clear_of_the_awnings() -> void:
	var row: HavenLamps = autofree(HavenLamps.of(_place, Vector3.ZERO, null))
	var shops: Array[Vector2] = []
	var crowded: int = 0
	var unlit: int = 0

	for pieces: Array in _plan._pieces.values():
		for piece: Array in pieces:
			if WildsHavenParts.SHOPS.has(piece[0]):
				shops.append(piece[1])

	assert_gt(_plan.avenue_lamps.size(), 30)
	assert_eq(row.get_child_count(), _plan.avenue_lamps.size())
	row.light_up(1.0)

	for index in _plan.avenue_lamps.size():
		var spot: Vector2 = _plan.avenue_lamps[index]
		var lamp: OmniLight3D = row.get_child(index)
		var near: Callable = func(shop: Vector2) -> bool: return shop.distance_to(spot) < AWNING

		crowded += int(shops.any(near))
		unlit += int(not lamp.visible or lamp.position.y < _place.floor_at(spot.x, spot.y) + 3.0)

	assert_eq(crowded, 0, "posts through an awning")
	assert_eq(unlit, 0, "posts with no light")


func test_a_shop_fits_between_the_door_and_the_corner_of_its_house() -> void:
	for part: int in WildsHavenParts.HOMES:
		if part == WildsHavenParts.Part.COTTAGE:
			continue

		var half: float = WildsHavenParts.HOMES[part]["wide"] * 0.5

		assert_true(WildsHavenParts.SHOP_SIDE.has(part), WildsPlaceParts.name_of(part))
		assert_gt(half - WildsHavenParts.SHOP_INSET, WildsHavenParts.SHOP_BOX.x * 0.5)
