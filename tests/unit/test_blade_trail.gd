extends GutTest
## Rastro do corte: a fita fica na metade de fora da lâmina. Da guarda, ela varria o peito no corte
## diagonal e parecia uma placa branca colada no corpo.

const BLADE_LENGTH: float = 1.0
const STEP_SECONDS: float = 1.0 / 60.0
const SWING_STEP: Vector3 = Vector3(0.1, 0.0, 0.0)

var _base: Node3D
var _tip: Node3D


func test_the_ribbon_keeps_off_the_inner_half_of_the_blade() -> void:
	var trail: BladeTrail = _swung(3, STEP_SECONDS)
	var vertices: PackedVector3Array = _vertices_of(trail, 0)

	assert_gt(vertices.size(), 0, "a fita foi desenhada")

	for vertex in vertices:
		assert_gte(vertex.y, BLADE_LENGTH * BladeTrail.INNER_SHARE - 0.01, "longe da guarda")


## The last cut of a combo: past the point, with thin arcs beside the ribbon.
func test_a_great_cut_reaches_past_the_point_and_leaves_thin_arcs() -> void:
	var trail: BladeTrail = _swung(0, STEP_SECONDS)
	var ribbon_top: float = 0.0
	var arc_low: float = INF

	trail.overreach = 0.5
	trail.echoes = [Vector3(2.0, 2.1, 1.0)]
	_swing(trail, 3, STEP_SECONDS)

	for vertex in _vertices_of(trail, 0):
		ribbon_top = maxf(ribbon_top, vertex.y)

	for vertex in _vertices_of(trail, 1):
		arc_low = minf(arc_low, vertex.y)

	assert_almost_eq(ribbon_top, BLADE_LENGTH * (1.0 + 0.2 * 0.5), 0.01)
	assert_gt(arc_low, ribbon_top, "apart from the ribbon")


func test_the_ribbon_turns_to_its_aged_colour() -> void:
	var trail: BladeTrail = _swung(0, STEP_SECONDS)
	var colors: PackedColorArray

	trail.color = Color(1.0, 1.0, 1.0, 1.0)
	trail.aged_color = Color(1.0, 0.0, 0.0)
	_swing(trail, 5, STEP_SECONDS)
	colors = (trail.mesh as ImmediateMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]

	assert_almost_eq(colors[-1].b, 1.0, 0.01, "white where the blade is")
	assert_lt(colors[0].b, 0.5, "red where it was")


## Twice the frames, the same way of the blade: not twice the vertices.
func test_the_ribbon_costs_no_more_with_many_frames_per_second() -> void:
	var slow: int = _vertices_of(_swung(4, STEP_SECONDS, 4.0), 0).size()
	var fast: int = _vertices_of(_swung(16, STEP_SECONDS * 0.25, 1.0), 0).size()

	assert_lt(float(fast), slow * 1.5)


func _swung(steps: int, seconds: float, way: float = 1.0) -> BladeTrail:
	var trail: BladeTrail = BladeTrail.new()

	_base = Node3D.new()
	_tip = Node3D.new()
	add_child_autofree(trail)
	add_child_autofree(_base)
	add_child_autofree(_tip)
	_tip.position = Vector3.UP * BLADE_LENGTH
	trail.follow(_base, _tip)
	trail.start_cut()
	_swing(trail, steps, seconds, way)

	return trail


func _swing(trail: BladeTrail, steps: int, seconds: float, way: float = 1.0) -> void:
	for step in steps:
		_base.position += SWING_STEP * way
		_tip.position += SWING_STEP * way
		trail._process(seconds)
		trail._catch_up()


func _vertices_of(trail: BladeTrail, surface: int) -> PackedVector3Array:
	return (trail.mesh as ImmediateMesh).surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
