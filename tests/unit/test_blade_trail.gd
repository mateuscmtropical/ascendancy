extends GutTest
## Rastro do corte: a fita fica na metade de fora da lâmina. Da guarda, ela varria o peito no corte
## diagonal e parecia uma placa branca colada no corpo.

const BLADE_LENGTH: float = 1.0
const STEP_SECONDS: float = 1.0 / 60.0
const SWING_STEP: Vector3 = Vector3(0.1, 0.0, 0.0)


func test_the_ribbon_keeps_off_the_inner_half_of_the_blade() -> void:
	var trail: BladeTrail = BladeTrail.new()
	var base: Node3D = Node3D.new()
	var tip: Node3D = Node3D.new()
	var vertices: PackedVector3Array

	add_child_autofree(trail)
	add_child_autofree(base)
	add_child_autofree(tip)
	tip.position = Vector3.UP * BLADE_LENGTH
	trail.follow(base, tip)
	trail.start_cut()

	for step in 3:
		base.position += SWING_STEP
		tip.position += SWING_STEP
		trail._process(STEP_SECONDS)

	vertices = (trail.mesh as ImmediateMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

	assert_gt(vertices.size(), 0, "a fita foi desenhada")

	for vertex in vertices:
		assert_gte(vertex.y, BLADE_LENGTH * BladeTrail.INNER_SHARE - 0.01, "longe da guarda")
