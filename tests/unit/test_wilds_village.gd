extends GutTest
## A vila do plano do andar (world/wilds_village_plan.gd): rua de pedra de porta a porta, casa de
## frente para a rua e sem pisar em nada, quintal com relva, cenário na densidade da referência, e a
## massa de longe com telhado e cor em vez de caixa branca.

const SEED: int = Wilds.DEFAULT_SEED
## Peças de cenário por prédio em Hateno (Zelda Breath of the Wild): 536 para 24.
const PIECES_PER_HOUSE: float = 22.0
const STEP: float = 1.0

var _terrain: WildsTerrain
var _place: WildsPlace
var _layout: WildsPlaceLayout


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED, 0, null)
	_place = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.VILLAGE)
	_layout = _place.layout


func test_the_main_street_is_paved_from_gate_to_gate() -> void:
	var street: Curve2D = Curve2D.new()
	var unpaved: int = 0

	for point in WildsVillagePlan.MAIN_STREET:
		street.add_point(_layout.at(point.x, point.y))

	for index in int(street.get_baked_length() / STEP):
		var spot: Vector2 = street.sample_baked(index * STEP)
		var read: Vector3 = _layout.street_map.spot_at(spot.x, spot.y)

		unpaved += int(read.x >= 0.0 or read.z > WildsRoadside.STRIP_FROM * 0.5)

	assert_eq(unpaved, 0, "stone all the way")


func test_back_lanes_are_dirt() -> void:
	var lane: Array = WildsVillagePlan.LANES[0]
	var middle: Vector2 = lane[2].lerp(lane[3], 0.5)
	var spot: Vector2 = _layout.at(middle.x, middle.y)
	var read: Vector3 = _layout.street_map.spot_at(spot.x, spot.y)

	assert_lt(read.x, 0.0, "on the lane")
	assert_gt(read.z, WildsRoadside.STRIP_FROM, "wheel ruts and a strip of grass, not stone")


func test_houses_face_a_street_and_stand_on_nothing_else() -> void:
	var wall: Rect2 = _place.core().grow(-WildsVillagePlan.WALL_INSET)

	assert_gte(_layout.houses.size(), 24, "as many as the reference village")
	assert_eq(_layout.house_parts.size(), _layout.houses.size())

	for index in _layout.houses.size():
		var house: WildsPlaceLot = _layout.houses[index]
		var front: float = _layout.street_distance(house.at(0.0, 0.0))
		var others: Array = _layout.houses.slice(index + 1) + _layout.yards
		var on_street: Array = Array(house.outline()).filter(
			func(point: Vector2) -> bool: return _layout.street_distance(point) <= 0.0
		)

		# A casa que passa da dobra fica um pouco mais longe da rua do que o recuo.
		assert_lt(front, WildsVillagePlan.LANE_SETBACK + 1.5, "house %d by a street" % index)
		assert_eq(on_street.size(), 0, "house %d off the street" % index)
		assert_false(others.any(house.overlaps), "house %d on its own lot" % index)
		assert_true(Array(house.outline()).all(wall.has_point), "house %d inside" % index)


func test_plants_leave_streets_and_houses_free() -> void:
	var bad: Array = _layout.plants.filter(
		func(plant: Array) -> bool:
			var is_square_tree: bool = plant[0] == WildsFlora.Kind.OLD_TREE_WIDE

			return (
				not is_square_tree
				and (
					_layout.street_distance(plant[1]) <= 0.0
					or _layout.house_distance(plant[1]) <= 0.0
				)
			)
	)

	assert_gt(_layout.plants.size(), 100)
	assert_eq(bad.size(), 0)


func test_the_village_is_as_dressed_as_the_reference() -> void:
	var dressing: Array = _layout.pieces.filter(
		func(piece: Array) -> bool: return not WildsPlaceParts.is_house(piece[0])
	)
	var lamps: Array = dressing.filter(
		func(piece: Array) -> bool: return piece[0] == WildsPlaceParts.Part.LAMP_POST
	)

	assert_gt(float(dressing.size()) / _layout.houses.size(), PIECES_PER_HOUSE)
	assert_gt(lamps.size(), 8)
	assert_gt(_layout.yards.size(), 10)


func test_the_domes_village_has_its_landmarks_and_only_its_own_houses() -> void:
	var theme: Dictionary = WildsVillageTheme.DOMES
	var counts: Dictionary[int, int] = {}
	var own: Array = theme[&"main"] + theme[&"lane"] + theme[&"square"].values()

	for piece: Array in _layout.pieces:
		counts[piece[0]] = counts.get(piece[0], 0) + 1

	assert_eq(WildsVillageTheme.of(_place), theme)
	assert_eq(counts.get(WildsPlaceParts.Part.DOME_CHURCH, 0), 1)
	assert_eq(counts.get(WildsPlaceParts.Part.DOME_BELL_TOWER, 0), 1)
	assert_eq(counts.get(WildsPlaceParts.Part.DOME_EGG, 0), 1)
	assert_eq(counts.get(WildsPlaceParts.Part.DOME_PORTAL, 0), 2, "one at each end")
	assert_gt(counts.get(WildsPlaceParts.Part.UMBRELLA_PINE, 0), 8)
	assert_gt(counts.get(WildsPlaceParts.Part.WHEAT, 0), 100)
	assert_true(_layout.house_parts.all(own.has), "no house borrowed from another town")


func test_every_planned_piece_and_plant_lands_in_one_chunk() -> void:
	var probe: WildsPlaceProbe = WildsPlaceProbe.new(_terrain, _place)
	var planned: Dictionary[int, int] = {}
	var near: Rect2 = _place.core().grow(WildsVillagePlan.OUTSKIRTS)

	for piece: Array in _layout.pieces:
		planned[piece[0]] = planned.get(piece[0], 0) + 1

	for part in planned:
		assert_eq(probe.count(part), planned[part], WildsPlaceParts.Part.find_key(part))

	assert_eq(probe.flora_spots().filter(near.has_point).size(), _layout.plants.size())


func test_yards_are_lawn_and_only_the_house_foot_is_earth() -> void:
	var clearing: WildsClearing = _terrain.clearing
	var house: WildsPlaceLot = _layout.houses[0]
	var yard: Vector2 = _layout.yards[0].center
	var street: Vector2 = _layout.at(0.0, 0.0)
	var color: Color = WildsChunkBuilder.ground_color(
		_terrain, yard.x, yard.y, _terrain.height_at(yard.x, yard.y)
	)

	assert_lt(color.a, WildsGrass.SHORE_LIMIT, "grass grows in the yard")
	assert_false(clearing.is_built(yard.x, yard.y))
	assert_true(clearing.is_built(house.center.x, house.center.y))
	assert_false(clearing.is_area_built(Rect2(yard, Vector2.ONE * 4.0)))
	assert_true(clearing.is_road(street.x, street.y), "no clutter on the square")
	assert_eq(WildsRoadside.map_near(clearing, street), _layout.street_map)
	assert_true(WildsRoadside.lawn_near(clearing, street).has_point(yard), "trimmed lawn")
	assert_null(WildsRoadside.map_near(clearing, Vector2(1200.0, -2600.0)), "wild grass far away")


func test_both_villages_have_their_own_plan_and_no_seed_changes_it() -> void:
	var villages: Array = _terrain.clearing.pads.places.filter(
		func(place: WildsPlace) -> bool: return place.kind == WildsPlace.Kind.VILLAGE
	)
	var other: WildsTerrain = WildsTerrain.new(SEED + 1, 0, null)
	var same: WildsPlace = WildsPlaceProbe.place_of(other, WildsPlace.Kind.VILLAGE)

	assert_eq(villages.size(), 2)
	assert_ne(villages[0].layout.pieces.size(), villages[1].layout.pieces.size())
	assert_eq(same.layout, _layout, "drawn once")


func test_the_far_mass_is_the_house_in_one_cheap_mesh() -> void:
	for part: int in WildsVillageTheme.PLAIN[&"main"] + WildsVillageTheme.DOMES[&"main"]:
		var mass: ArrayMesh = WildsPlaceModels.far_mesh_of(part)
		var colors: PackedColorArray = mass.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var tones: Dictionary[Color, bool] = {}
		var size: Vector3 = WildsPlaceParts.size_of(part)

		for color in colors:
			tones[color] = true

		assert_eq(mass.get_surface_count(), 1, "one draw")
		assert_gt(mass.get_aabb().size.y, size.y * 0.75, "roof and all")
		assert_gt(tones.size(), 2, "wall, roof and window colors")
		assert_eq(mass.surface_get_material(0), WildsPaintedMesh.material(), "shared material")


func test_every_painted_piece_has_a_mesh() -> void:
	for part: int in WildsPlaceParts.SPECS:
		if WildsPlaceParts.SPECS[part].has("painted"):
			var mesh: Mesh = WildsPlaceModels.meshes_of(part)[0][0]

			assert_gt(mesh.get_faces().size(), 0, WildsPlaceParts.Part.find_key(part))


func test_the_ground_shader_gets_the_streets_of_the_village_on_stage() -> void:
	var chunk: WildsChunk = WildsChunkBuilder.build(
		_terrain, Vector2i((_place.center / WildsChunk.SIZE).floor())
	)

	assert_eq(chunk.street_map, _layout.street_map)
	assert_true(ProjectSettings.has_setting("shader_globals/place_map"))
	assert_true(ProjectSettings.has_setting("shader_globals/place_rect"))
	assert_true(ProjectSettings.has_setting("shader_globals/place_paving"))
