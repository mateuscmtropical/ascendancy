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
	var shave: Plane = Plane(Vector3.UP, 1.0 - PlaneSlicer.MIN_CREST / 2.0)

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


func test_a_surface_wholly_on_one_side_is_left_out_of_the_other_part() -> void:
	var two_tone: MeshSurfaces = MeshSurfaces.read(_box)
	var hat: BoxMesh = BoxMesh.new()
	var hat_arrays: Array
	var hat_points: PackedVector3Array
	var halves: Array[MeshSurfaces]

	hat.size = Vector3(1.0, 0.2, 1.0)
	hat_arrays = hat.get_mesh_arrays()
	hat_points = hat_arrays[Mesh.ARRAY_VERTEX]
	hat_arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, Vector3.UP * 0.8) * hat_points
	two_tone.add(hat_arrays, StandardMaterial3D.new())
	halves = PlaneSlicer.split_surfaces(two_tone, _flat_cut(), _cap_material)

	assert_eq(halves[PlaneSlicer.BELOW].arrays.size(), 2, "the box and the cap, no empty hat")
	assert_eq(halves[PlaneSlicer.ABOVE].arrays.size(), 3, "the box, the hat and the cap")
	assert_gt(halves[PlaneSlicer.BELOW].positions().size(), 0)
	assert_eq(halves[PlaneSlicer.BELOW].materials.back(), _cap_material)


## Casco feito dos vértices crus da malha fazia o topo do morro rachar para os dois lados.
func test_both_parts_of_a_cut_piece_collide_with_the_hull_the_engine_cleans() -> void:
	var holder: Node3D = add_child_autofree(Node3D.new())
	var view: MeshInstance3D = MeshInstance3D.new()
	var lower: BreakablePiece
	var upper: BreakablePiece

	view.mesh = _box
	holder.add_child(view)
	lower = BreakablePiece.make_from_mesh(view, Destruction.Substance.STONE)
	holder.add_child(lower)
	upper = PlaneSlicer.split_piece(lower, Plane(Vector3.UP, CUT_HEIGHT))

	assert_eq(_hull_points(lower), 8, "a cut box is still a box of 8 corners")
	assert_eq(_hull_points(upper), 8)


func _hull_points(piece: BreakablePiece) -> int:
	var shape: ConvexPolygonShape3D = (piece.get_child(0) as CollisionShape3D).shape

	return shape.points.size()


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
