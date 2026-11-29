extends GutTest

const CUT_HEIGHT: float = 0.3

var _box: BoxMesh = BoxMesh.new()
var _cap_material: StandardMaterial3D = StandardMaterial3D.new()


func before_each() -> void:
	_box.size = Vector3(2.0, 2.0, 2.0)


func test_a_cut_through_the_middle_gives_two_closed_parts_at_the_plane() -> void:
	var halves: Array[ArrayMesh] = PlaneSlicer.split(_box, _flat_cut(), _cap_material)
	var below: AABB = halves[PlaneSlicer.BELOW].get_aabb()
	var above: AABB = halves[PlaneSlicer.ABOVE].get_aabb()

	assert_almost_eq(below.position.y, -1.0, 0.001)
	assert_almost_eq(below.end.y, CUT_HEIGHT, 0.001)
	assert_almost_eq(above.position.y, CUT_HEIGHT, 0.001)
	assert_almost_eq(above.end.y, 1.0, 0.001)
	assert_almost_eq(below.size.x, 2.0, 0.001, "the side walls go all the way down to the cut")


func test_each_part_gets_a_cap_of_raw_earth_facing_out_of_the_wound() -> void:
	var halves: Array[ArrayMesh] = PlaneSlicer.split(_box, _flat_cut(), _cap_material)
	var below: ArrayMesh = halves[PlaneSlicer.BELOW]
	var above: ArrayMesh = halves[PlaneSlicer.ABOVE]
	var below_cap: int = below.get_surface_count() - 1
	var above_cap: int = above.get_surface_count() - 1

	assert_eq(below.surface_get_material(below_cap), _cap_material)
	assert_almost_eq(_cap_area(below, below_cap), 4.0, 0.001, "the whole 2 x 2 wound is covered")
	assert_almost_eq(_cap_normal(below, below_cap), Vector3.UP, Vector3.ONE * 0.001)
	assert_almost_eq(_cap_normal(above, above_cap), Vector3.DOWN, Vector3.ONE * 0.001)
	assert_true(_faces_follow_their_normals(below, below_cap), "the cap is not drawn inside out")
	assert_true(_faces_follow_their_normals(above, above_cap))


func test_a_cut_that_only_shaves_a_sliver_leaves_the_piece_whole() -> void:
	var shave: Plane = Plane(Vector3.UP, 1.0 - PlaneSlicer.MIN_SLIVER / 2.0)

	assert_eq(PlaneSlicer.split(_box, shave, _cap_material).size(), 0)
	assert_eq(PlaneSlicer.split(_box, Plane(Vector3.UP, 5.0), _cap_material).size(), 0)


func test_a_slanted_cut_slices_slanted_and_the_same_way_every_time() -> void:
	var slant: Plane = Plane(Vector3(0.3, 1.0, 0.0).normalized(), 0.1)
	var first: Array[ArrayMesh] = PlaneSlicer.split(_box, slant, _cap_material)
	var second: Array[ArrayMesh] = PlaneSlicer.split(_box, slant, _cap_material)

	assert_eq(first[PlaneSlicer.ABOVE].get_faces(), second[PlaneSlicer.ABOVE].get_faces())
	assert_true(
		Array(first[PlaneSlicer.ABOVE].get_faces()).all(
			func(point: Vector3) -> bool: return slant.distance_to(point) > -0.001
		)
	)


func _flat_cut() -> Plane:
	return Plane(Vector3.UP, CUT_HEIGHT)


func _cap_area(mesh: ArrayMesh, surface: int) -> float:
	var points: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var area: float = 0.0

	for first in range(0, points.size(), 3):
		area += (
			(points[first + 1] - points[first]).cross(points[first + 2] - points[first]).length()
		)

	return area / 2.0


func _cap_normal(mesh: ArrayMesh, surface: int) -> Vector3:
	return mesh.surface_get_arrays(surface)[Mesh.ARRAY_NORMAL][0]


## A ordem dos cantos da tampa segue a mesma convenção que a da malha da caixa.
func _faces_follow_their_normals(mesh: ArrayMesh, cap: int) -> bool:
	return _winding(mesh, 0) == _winding(mesh, cap)


func _winding(mesh: ArrayMesh, surface: int) -> float:
	var arrays: Array = mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]

	return signf((points[1] - points[0]).cross(points[2] - points[0]).dot(normals[0]))
