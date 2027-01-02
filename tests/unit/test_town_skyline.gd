extends GutTest
## The towns seen from outside the loaded chunks: every house of the city stands in the skyline, in
## its place and at its height; a loaded chunk hides its masses near by; the masses stay cheap.

const SETTLE_MS: int = 120_000
const HOUSE: int = WildsPlaceParts.Part.HOUSE_SOBRADO_8
const TALLEST_ROOF: float = 60.0

var _streamer: WildsStreamer
var _skyline: TownSkyline


func before_all() -> void:
	var focus: Node3D = Node3D.new()

	_streamer = WildsStreamer.new()
	_streamer.view_radius = 1
	_streamer.focus = focus
	_streamer.add_child(focus)
	add_child(_streamer)
	_streamer.open_world(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_skyline = TownSkyline.new()
	_skyline.streamer = _streamer
	add_child(_skyline)
	# OwnThreads runs in real time even when --fixed-fps advances 120 simulated
	# seconds in a few seconds of wall time.
	var deadline: int = Time.get_ticks_msec() + SETTLE_MS
	while not _skyline.is_settled() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


func after_all() -> void:
	# On timeout let both _exit_tree methods join their workers before free().
	remove_child(_skyline)
	remove_child(_streamer)
	_skyline.free()
	_streamer.free()


func test_a_house_becomes_a_box_with_a_roof_of_the_same_size() -> void:
	var mass: TownMass = TownMass.of(HOUSE, 500)
	var size: Vector3 = WildsPlaceParts.size_of(HOUSE)
	var top: float = 0.0

	for point in mass.points:
		top = maxf(top, point.y)

	assert_between(mass.triangle_count(), 10, 14)
	assert_almost_eq(top, size.y, size.y * 0.2, "as tall as the real one")
	assert_eq(mass.points.size(), mass.uvs.size())


func test_a_landmark_with_a_far_model_is_seen_from_afar_in_its_own_colours() -> void:
	for part: int in [
		WildsWaterParts.Part.WATER_HOUSE,
		WildsWaterParts.Part.RAIN_GATE,
		WildsPlaceParts.Part.GLASS_TOWER,
		WildsPlaceParts.Part.GLASS_GATE,
	]:
		var mass: TownMass = TownMass.of(WildsPlaceParts.distant_of(part), 1)
		var brightest: float = 0.0

		for color in mass.colors:
			brightest = maxf(brightest, color.get_luminance())

		assert_true(TownSkyline.is_seen_far(part), WildsPlaceParts.name_of(part))
		assert_gt(brightest, 0.4, "%s is not a dark block" % WildsPlaceParts.name_of(part))


func test_indexed_mass_preserves_every_corner_in_order_including_window_seams() -> void:
	var mass: TownMass = TownMass.of(HOUSE, 500)
	var joined: TownMass = TownMass.new()

	# Include an overlapping copy with identical positions/normals but different window UVs.
	joined.add(mass, Transform3D.IDENTITY, 0)
	joined.add(mass, Transform3D.IDENTITY, 3)

	var points: PackedVector3Array = joined.points
	var normals: PackedVector3Array = joined.normals
	var colors: PackedColorArray = joined.colors
	var uvs: PackedVector2Array = joined.uvs

	joined.index_for_render()
	assert_gt(joined.indices.size(), 0, "indexed, not just the same triangle soup")
	assert_lt(joined.points.size(), points.size())
	assert_eq(joined.indices.size(), points.size())
	assert_eq(joined.triangle_count(), mass.triangle_count() * 2)

	for corner in joined.indices.size():
		var vertex: int = joined.indices[corner]

		assert_eq(joined.points[vertex], points[corner])
		assert_eq(joined.normals[vertex], normals[corner])
		assert_eq(joined.colors[vertex], colors[corner])
		assert_eq(joined.uvs[vertex], uvs[corner])


func test_indexed_and_unindexed_copies_keep_their_offsets_in_the_joined_mesh() -> void:
	var house: TownMass = TownMass.of(HOUSE, 500)
	var single: TownMass = TownMass.new()
	var joined: TownMass = TownMass.new()
	var reference: TownMass = TownMass.new()

	single._add_face([Vector3.RIGHT, Vector3.UP, Vector3.BACK], Color.BLACK)

	for item: TownMass in [single, house, single, house]:
		reference.add(item, Transform3D.IDENTITY, 0)

	house.index_for_render()

	for item: TownMass in [single, house, single, house]:
		joined.add(item, Transform3D.IDENTITY, 0)

	assert_eq(joined.indices.size(), reference.points.size())

	for corner in joined.indices.size():
		var vertex: int = joined.indices[corner]

		assert_eq(joined.points[vertex], reference.points[corner])
		assert_eq(joined.normals[vertex], reference.normals[corner])
		assert_eq(joined.colors[vertex], reference.colors[corner])
		assert_eq(joined.uvs[vertex], reference.uvs[corner])


func test_render_index_does_not_inflate_disjoint_triangles() -> void:
	var mass: TownMass = TownMass.new()

	mass._add_face([Vector3.ZERO, Vector3.RIGHT, Vector3.UP], Color.WHITE)
	mass._add_face([Vector3.ZERO, Vector3.RIGHT, Vector3.UP], Color.BLACK)
	mass.index_for_render()

	assert_true(mass.indices.is_empty())
	assert_eq(mass.triangle_count(), 2)


func test_every_town_stands_in_the_skyline() -> void:
	assert_true(_skyline.is_settled(), "ready in time")

	for place in _streamer.terrain.clearing.pads.places:
		if place.kind in [WildsPlace.Kind.CITY_BIG, WildsPlace.Kind.CITY_MEDIUM]:
			assert_gt(_triangles_near(place), 3000, "%s has its houses" % place.name)
		elif place.kind == WildsPlace.Kind.VILLAGE:
			assert_gt(_triangles_near(place), 60, "%s has its houses" % place.name)


func test_the_masses_stand_on_the_ground_of_the_city() -> void:
	for place in _streamer.terrain.clearing.pads.places:
		if place.kind != WildsPlace.Kind.CITY_BIG:
			continue

		var nearby: Array = _chunks_near(place)
		assert_false(nearby.is_empty(), "the big city has ground samples")
		for shown: MeshInstance3D in nearby:
			var box: AABB = shown.global_transform * shown.get_aabb()
			var middle: Vector3 = box.get_center()

			assert_between(
				_streamer.terrain.height_at(middle.x, middle.z),
				box.position.y - TALLEST_ROOF,
				box.end.y + TALLEST_ROOF
			)


func test_a_loaded_chunk_shows_its_masses_only_far_away() -> void:
	if _skyline._chunks.is_empty():
		fail_test("no city chunks were built")
		return

	var coords: Vector2i = _skyline._chunks.keys()[0]
	var group: Vector2i = TownSkyline.group_of(coords)

	assert_true(_skyline._groups[group].visible, "nothing loaded: one draw for the group")
	assert_false(_skyline._chunks[coords].visible)

	_skyline._on_chunk_loaded(WildsChunk.new(coords), null)

	assert_false(_skyline._groups[group].visible)
	assert_true(_skyline._chunks[coords].visible)
	assert_eq(_skyline._chunks[coords].visibility_range_begin, TownSkyline.NEAR)

	_skyline._on_chunk_unloaded(coords)

	assert_true(_skyline._groups[group].visible, "gone: the group again")


func test_the_skyline_of_the_whole_floor_is_cheap() -> void:
	var triangles: int = 0

	for group: MeshInstance3D in _skyline._groups.values():
		triangles += _count(group)

	gut.p("%d triangles, %d groups" % [triangles, _skyline._groups.size()])
	assert_lt(triangles, 220000)

	for layer: Dictionary in [_skyline._chunks, _skyline._groups]:
		var stored: int = 0
		var corners: int = 0

		for mesh_node: MeshInstance3D in layer.values():
			stored += mesh_node.mesh.surface_get_array_len(0)
			corners += 3 * _count(mesh_node)

		assert_lt(stored, corners, "the real layer reuses vertices, not just the test fixture")


func _triangles_near(place: WildsPlace) -> int:
	var sum: int = 0

	for shown in _chunks_near(place):
		sum += _count(shown)

	return sum


func _chunks_near(place: WildsPlace) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []

	for coords in _skyline._chunks:
		if place.core().intersects(Rect2(Vector2(coords) * WildsChunk.SIZE, Vector2.ONE * 64.0)):
			found.append(_skyline._chunks[coords])

	return found


static func _count(shown: MeshInstance3D) -> int:
	@warning_ignore("integer_division")
	return (
		maxi(shown.mesh.surface_get_array_index_len(0), shown.mesh.surface_get_array_len(0)) / 3
	)
