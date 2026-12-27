extends GutTest
## A silhueta dos Arcos Longos conserva o segundo andar só onde ele existe,
## com o mesmo lote, posições, material e limites da versão anterior.

var _ground_calls: int = 0


func _line(bays: String) -> LongArches.Line:
	var found: LongArches.Line = LongArches.Line.new()

	found.bays = bays
	for index: int in range(bays.length() + 1):
		found.piers.append(Vector3(float(index) * LongArches.BAY, 32.0, 0.0))

	return found


func _low(_x: float, _z: float) -> float:
	_ground_calls += 1
	return 10.0


func _mixed(x: float, _z: float) -> float:
	_ground_calls += 1
	return 30.0 if x > 21.0 else 10.0


func test_four_corners_are_shared_with_the_open_section() -> void:
	var line: LongArches.Line = _line("a")
	var seen: Array[Vector2] = []
	var ground: Callable = func(x: float, z: float) -> float:
		seen.append(Vector2(x, z))
		return 12.0 if x < 0.0 and z < 0.0 else 30.0

	assert_eq(ArchesSection.foot_of(line, 0, ground), 12.0)
	assert_eq(seen.size(), 4)
	assert_true(ArchesSection.has_low_tier_at(line, 0, ground))
	assert_eq(seen.size(), 8)
	assert_true(
		ArchesSection.has_low_tier_at(line, 0, func(_x: float, _z: float) -> float: return 18.89)
	)
	assert_false(
		ArchesSection.has_low_tier_at(line, 0, func(_x: float, _z: float) -> float: return 18.91)
	)


func test_eligible_batch_uses_the_same_transforms_and_one_draw_group() -> void:
	var line: LongArches.Line = _line("agga")
	var middle: Vector3 = line.piers[2]

	_ground_calls = 0
	var spots: Dictionary[String, Array] = ArchesView.sky_spots(line, Vector2i(0, 4), middle, _low)
	var transforms: Array = spots.get(ArchesView.SKY_DUAL_BAY, [])

	assert_eq(_ground_calls, 20, "quatro cantos por cinco pilares, sem releitura")
	assert_eq(spots.size(), 1)
	assert_eq(transforms.size(), 4)

	for index: int in transforms.size():
		assert_eq(transforms[index], ArchesSection.stand(line, index).translated(-middle))


func test_mixed_depth_preserves_the_original_batch_and_stops_early() -> void:
	var line: LongArches.Line = _line("agga")
	var middle: Vector3 = line.piers[2]

	_ground_calls = 0
	var spots: Dictionary[String, Array] = ArchesView.sky_spots(
		line, Vector2i(0, 4), middle, _mixed
	)
	var transforms: Array = spots.get(ArchesView.SKY_BAY, [])

	assert_lt(_ground_calls, 20)
	assert_eq(spots.size(), 1)
	assert_eq(transforms.size(), 4)

	for index: int in transforms.size():
		assert_eq(transforms[index], ArchesSection.stand(line, index).translated(-middle))


func test_special_bays_do_not_gain_an_invented_lower_arch() -> void:
	var line: LongArches.Line = _line("aCgS")

	_ground_calls = 0
	assert_false(ArchesView.uses_dual_sky(line, Vector2i(0, 4), _low))
	assert_eq(_ground_calls, 0, "o teste da letra vem antes dos testes de chão")

	line = _line("aW-a")
	var middle: Vector3 = line.piers[2]
	var spots: Dictionary[String, Array] = ArchesView.sky_spots(line, Vector2i(0, 4), middle, _low)
	var wide: Array = spots.get("arches_sky_wide", [])

	assert_eq(spots.size(), 2)
	assert_eq(spots.get(ArchesView.SKY_DUAL_BAY, []).size(), 2)
	assert_eq(wide.size(), 1)
	if wide.size() == 1:
		assert_eq(wide[0], ArchesSection.stand(line, 1).translated(-middle))

	assert_eq(_ground_calls, 16)


func test_actual_gorge_and_mixed_slot_follow_the_terrain() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	var upper: LongArches.Line = LongArches.line_of("upper")

	assert_true(ArchesView.uses_dual_sky(upper, Vector2i(32, 40), terrain.height_at))
	assert_false(ArchesView.uses_dual_sky(upper, Vector2i(8, 16), terrain.height_at))


func test_asset_is_lighter_with_same_material_and_bounds() -> void:
	var original: Mesh = ArchesSection.mesh_of(ArchesView.SKY_BAY)
	var dual: Mesh = ArchesSection.mesh_of(ArchesView.SKY_DUAL_BAY)
	var old_box: AABB = original.get_aabb()
	var new_box: AABB = dual.get_aabb()

	assert_eq(original.get_surface_count(), 1)
	assert_eq(dual.get_surface_count(), 1)
	assert_eq(original.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size(), 46 * 3)
	assert_eq(dual.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size(), 44 * 3)
	assert_eq(dual.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), 78)
	assert_lt(old_box.position.distance_to(new_box.position), 0.001)
	assert_lt(old_box.size.distance_to(new_box.size), 0.001)
	assert_eq(
		original.surface_get_material(0).resource_path, dual.surface_get_material(0).resource_path
	)

	var piece: Node = (
		(load("res://art/glasshaven/arches_sky_dual.gltf") as PackedScene).instantiate()
	)

	assert_eq(piece.find_children("*", "StaticBody3D", true, false).size(), 0)
	piece.free()
