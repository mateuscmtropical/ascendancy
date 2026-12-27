extends GutTest
## O perfil visual distante segue a forma do rio e da lagoa sem acrescentar triângulos, mexer no
## fluxo ou depender de uma leitura da tela.

const NEAR_WATER: ShaderMaterial = preload("res://art/materials/wilds_water.tres")
const FAR_WATER: ShaderMaterial = preload("res://art/materials/wilds_water_far.tres")
const TEST_SEED: int = 20261128


func test_river_strip_keeps_lateral_sign_and_original_geometry() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var strip: PackedFloat32Array = _river_strip(false)
	var start_depth: float = WildsRiverLevels.SOURCE_DEPTH * WildsRiverLevels.WATER_FILL
	var finish_depth: float = WildsRiverLevels.MOUTH_DEPTH * WildsRiverLevels.WATER_FILL

	WildsChunkBuilder._add_river_strip(chunk, [Vector2.ZERO, Vector2(8.0, 0.0)], strip)
	assert_eq(chunk.water_vertices.size(), 4)
	assert_eq(chunk.water_indices, PackedInt32Array([0, 1, 2, 1, 3, 2]))
	assert_eq(chunk.water_colors.size(), 4)
	assert_eq(chunk.water_profile.size(), 4)
	assert_true(chunk.water_profile[0].is_equal_approx(Vector2(-1.0, start_depth)))
	assert_true(chunk.water_profile[1].is_equal_approx(Vector2(1.0, start_depth)))
	assert_true(chunk.water_profile[2].is_equal_approx(Vector2(-1.0, finish_depth)))
	assert_true(chunk.water_profile[3].is_equal_approx(Vector2(1.0, finish_depth)))
	assert_true(
		chunk.water_profile[0].lerp(chunk.water_profile[1], 0.5).is_equal_approx(
			Vector2(0.0, start_depth)
		)
	)
	assert_almost_eq(chunk.water_vertices[0].z, -1.2 * WildsRivers.BANK_REACH, 0.001)
	assert_almost_eq(chunk.water_vertices[3].z, 4.5 * WildsRivers.BANK_REACH, 0.001)
	assert_eq(chunk.water_colors[0].a, WildsRiverFlow.SHELTERED)


func test_river_source_cap_and_pond_have_radial_profiles() -> void:
	var river: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var pond: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var center_depth: float = WildsRiverLevels.SOURCE_DEPTH * WildsRiverLevels.WATER_FILL

	WildsChunkBuilder._add_river_strip(river, [Vector2.ZERO, Vector2(8.0, 0.0)], _river_strip(true))
	WildsChunkBuilder._add_lake(pond, Vector2(16.0, 16.0), 30.0, 2.0)

	assert_eq(river.water_vertices.size(), 4 + WildsChunkBuilder.SOURCE_CAP_STEPS + 2)
	assert_eq(river.water_profile.size(), river.water_vertices.size())
	assert_true(river.water_profile[4].is_equal_approx(Vector2(0.0, center_depth)))
	assert_true(river.water_profile[5].is_equal_approx(Vector2(1.0, center_depth)))
	assert_eq(river.water_indices.size(), 6 + WildsChunkBuilder.SOURCE_CAP_STEPS * 3)
	assert_eq(pond.water_vertices.size(), WildsChunkBuilder.LAKE_SIDES + 1)
	assert_eq(pond.water_indices.size(), WildsChunkBuilder.LAKE_SIDES * 3)
	assert_eq(pond.water_profile.size(), pond.water_vertices.size())
	assert_eq(pond.water_profile[0], Vector2(0.0, WildsRivers.LAKE_DEPTH))
	assert_eq(pond.water_profile[1], Vector2(1.0, WildsRivers.LAKE_DEPTH))
	assert_eq(pond.water_profile[pond.water_profile.size() - 1], pond.water_profile[1])


func test_near_and_far_share_the_same_uv_profile_without_screen_reads_far() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var view: WildsChunkView = add_child_autofree(WildsChunkView.new())
	var near: MeshInstance3D
	var far: MeshInstance3D
	var arrays: Array

	WildsChunkBuilder._add_lake(chunk, Vector2(16.0, 16.0), 30.0, 2.0)
	view.chunk = chunk
	view._add_water()
	near = view.get_node("Water")
	far = view.get_node("WaterFar")
	arrays = near.mesh.surface_get_arrays(0)

	assert_eq(near.mesh, far.mesh)
	assert_eq(arrays[Mesh.ARRAY_TEX_UV2], chunk.water_profile)
	assert_null(arrays[Mesh.ARRAY_TEX_UV], "sem sobreposição não aloca UV")
	assert_eq(arrays[Mesh.ARRAY_VERTEX], chunk.water_vertices)
	assert_eq(arrays[Mesh.ARRAY_INDEX], chunk.water_indices)
	assert_false(FAR_WATER.shader.code.contains("hint_screen_texture"))
	assert_false(FAR_WATER.shader.code.contains("hint_depth_texture"))
	assert_true(
		FAR_WATER.shader.code.contains(
			"profiled_column(water_profile, water_floor_depth, far_column)"
		)
	)
	assert_true(
		NEAR_WATER.shader.code.contains("profiled_column(water_profile, water_floor_depth, column)")
	)
	assert_true(NEAR_WATER.shader.code.contains("REFLECTION_STEPS = 14"))


func test_open_lake_and_special_mesh_have_a_fallback() -> void:
	var lake: WildsGreatLake = WildsGreatLake.new(func(_x: float, _z: float) -> float: return 8.0)
	var chunk: WildsChunk = WildsChunk.new(
		WildsChunk.coords_of(WildsGreatLake.CENTER.x + 250.0, WildsGreatLake.CENTER.y)
	)
	var code: String = FileAccess.get_file_as_string("res://art/shaders/water_glitter.gdshaderinc")

	WildsChunkBuilder._fill_great_lake(chunk, lake)
	assert_gt(chunk.water_vertices.size(), 0)
	assert_eq(chunk.water_profile.size(), chunk.water_vertices.size())
	assert_eq(chunk.water_profile[0], Vector2.ZERO)
	assert_true(code.contains("profile.y <= 0.0"))
	assert_true(code.contains("return fallback_column"))
	assert_true(code.contains("return max(bed_column(profile.x, profile.y), sampled_floor)"))
	assert_true(FAR_WATER.shader.code.contains("ISLAND_SLOPE = 0.3"))
	assert_true(FAR_WATER.shader.code.contains("min(bank, island)"))


func test_two_materials_use_same_water_palette_and_surface_tuning() -> void:
	for name: StringName in [
		&"glitter_spread",
		&"glitter_sheen",
		&"crest_need",
		&"sheltered_shoal_color",
		&"sheltered_body_color",
		&"sheltered_deep_color",
		&"far_floor_color",
	]:
		var near: Variant = NEAR_WATER.get_shader_parameter(name)
		var far: Variant = FAR_WATER.get_shader_parameter(name)

		assert_not_null(near, String(name))
		assert_eq(near, far, String(name))


func test_sampled_floor_preserves_each_surface_height_at_crossing() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var ground_at: Callable = func(_x: float, _z: float) -> float: return 1.0

	chunk.water_vertices = PackedVector3Array([Vector3(0.0, 2.0, 0.0), Vector3(0.0, 4.0, 0.0)])
	chunk.water_profile = PackedVector2Array([Vector2(1.0, 1.0), Vector2(-1.0, 1.0)])
	WildsWaterProfile.sample_floor(chunk, ground_at)

	assert_eq(chunk.water_vertices[0].y, 2.0)
	assert_eq(chunk.water_vertices[1].y, 4.0)
	assert_eq(chunk.water_floor_profile[0], Vector2(1.0, 0.0))
	assert_eq(chunk.water_floor_profile[1], Vector2(3.0, 0.0))


func test_floor_uv_is_uploaded_only_when_needed() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var dry_ground: Callable = func(_x: float, _z: float) -> float: return 3.0
	var deep_ground: Callable = func(_x: float, _z: float) -> float: return 0.0
	var view: WildsChunkView = add_child_autofree(WildsChunkView.new())

	WildsChunkBuilder._add_river_strip(
		chunk, [Vector2.ZERO, Vector2(8.0, 0.0)], _river_strip(false)
	)
	WildsWaterProfile.sample_floor(chunk, dry_ground)
	assert_true(chunk.water_floor_profile.is_empty(), "margem fora d'água não precisa de UV")
	WildsWaterProfile.sample_floor(chunk, deep_ground)
	assert_eq(chunk.water_floor_profile.size(), chunk.water_vertices.size())
	assert_eq(chunk.water_floor_profile[0], Vector2(2.0, 0.0))
	assert_eq(chunk.water_indices.size(), 6)

	view.chunk = chunk
	view._add_water()
	var near: MeshInstance3D = view.get_node("Water")
	var arrays: Array = near.mesh.surface_get_arrays(0)

	assert_eq(arrays[Mesh.ARRAY_TEX_UV], chunk.water_floor_profile)
	assert_eq(arrays[Mesh.ARRAY_TEX_UV2], chunk.water_profile)


func test_real_lagoon_has_water_profile_on_the_existing_mesh() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(TEST_SEED, 0, WildsClearing.hub_default())
	var chunk: WildsChunk = WildsChunkBuilder.build(terrain, WildsChunk.coords_of(-832.0, -96.0))
	var found_center: bool = false

	assert_gt(chunk.water_vertices.size(), 0)
	assert_eq(chunk.water_profile.size(), chunk.water_vertices.size())
	assert_eq(chunk.water_colors.size(), chunk.water_vertices.size())
	assert_eq(chunk.water_floor_profile.size(), chunk.water_vertices.size())

	for profile: Vector2 in chunk.water_profile:
		if absf(profile.y - WildsRivers.LAKE_DEPTH) < 0.001 and is_zero_approx(profile.x):
			found_center = true

	assert_true(found_center, "lagoa real da semente, centro com profundidade nominal de 2,6 m")


func _river_strip(source: bool) -> PackedFloat32Array:
	return PackedFloat32Array(
		[0.0, 0.0, 8.0, 0.0, 1.2, 4.5, 2.0, 1.8, 0.0, 1.0, 0.0, 1.0, float(source)]
	)
