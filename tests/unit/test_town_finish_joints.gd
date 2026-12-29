extends GutTest
## Coincident world-mapped UVs may be equivalent in the glTF but sample differently
## once the importer quantizes each triangle. Test the imported ArrayMesh, not JSON.

const GABLES: Array[PackedScene] = [
	preload("res://art/town/houses/hanseatica_w10_0.gltf"),
	preload("res://art/town/houses/hanseatica_w10_2.gltf"),
]
const PORCHES: Array[PackedScene] = [
	preload("res://art/town/houses/pedra_w8_0.gltf"),
	preload("res://art/town/houses/pedra_w8_1.gltf"),
]


func test_brick_gable_laps_behind_the_wall_without_an_open_seam() -> void:
	for model: PackedScene in GABLES:
		_check_skin(
			model,
			"M_TownBrick",
			Vector2(-2.055, 9.70),
			Vector2(-2.055, 9.58),
			Vector2(-2.055, 9.96)
		)


func test_front_step_laps_behind_the_garden_wall_without_an_open_seam() -> void:
	for model: PackedScene in PORCHES:
		_check_skin(
			model, "M_TownStone", Vector2(-0.825, 0.053), Vector2(-1.1, 0.25), Vector2(0.05, 0.06)
		)


func _check_skin(
	model: PackedScene, material: String, joint: Vector2, wall: Vector2, finish: Vector2
) -> void:
	var building: Node = model.instantiate()
	var skins: PackedFloat32Array = _front_skins(building, material, joint)
	var wall_skin: PackedFloat32Array = _front_skins(building, material, wall)
	var finish_skin: PackedFloat32Array = _front_skins(building, material, finish)

	building.free()
	assert_gte(skins.size(), 2, "both solids still cover the overlap")
	if skins.size() >= 2:
		assert_almost_eq(skins[0], -0.01, 0.001, "finish is 1 cm behind the outer skin")
		assert_almost_eq(skins[-1], 0.0, 0.001, "wall keeps its original facade plane")
	assert_false(wall_skin.is_empty(), "wall remains intact beside the lap")
	assert_false(finish_skin.is_empty(), "gable or step remains intact outside the lap")
	if not wall_skin.is_empty() and not finish_skin.is_empty():
		assert_almost_eq(wall_skin[-1], 0.0, 0.001)
		assert_almost_eq(finish_skin[-1], -0.01, 0.001)


func _front_skins(building: Node, material: String, point: Vector2) -> PackedFloat32Array:
	var depths := PackedFloat32Array()
	for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			if part.get_active_material(surface).resource_name != material:
				continue
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, indices.size(), 3):
				var a := part.transform * vertices[indices[i]]
				var b := part.transform * vertices[indices[i + 1]]
				var c := part.transform * vertices[indices[i + 2]]
				if absf(a.z) > 0.025 or absf(a.z - b.z) > 0.001 or absf(a.z - c.z) > 0.001:
					continue
				if absf((b - a).cross(c - a).z) < 0.000001:
					continue
				if Geometry2D.point_is_inside_triangle(
					point, Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y)
				):
					depths.append((a.z + b.z + c.z) / 3.0)
	depths.sort()
	return depths
