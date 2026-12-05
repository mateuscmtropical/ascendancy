extends GutTest
## O morro é partido onde o golpe passa de verdade: a altura, o rumo e a largura da lâmina e o
## lugar da explosão mudam o que sai.

const HILL: PackedScene = preload("res://art/destruction/sliced_hill.gltf")
const STRONG: float = 3000.0
const BLADE_THICKNESS: float = 0.7
const HILL_REACH: float = 14.0
const TOLERANCE: float = 0.02

var _stage: Node3D


func before_each() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var ground_shape: CollisionShape3D = CollisionShape3D.new()

	_stage = Node3D.new()
	add_child_autofree(_stage)
	ground_shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(ground_shape)
	_stage.add_child(ground)


func test_a_cut_leaves_stumps_at_the_height_the_blade_passed() -> void:
	var low_hill: FracturedBuilding = await _hill(Vector3(-40.0, 0.0, 0.0))
	var high_hill: FracturedBuilding = await _hill(Vector3(40.0, 0.0, 0.0))

	Destruction.strike(_cut_along(Vector3(-40.0, 1.4, 0.0), 8.0), _stage)
	Destruction.strike(_cut_along(Vector3(40.0, 3.0, 0.0), 8.0), _stage)

	assert_gt(_pieces(low_hill, true).size(), 5, "the top comes off")
	assert_almost_eq(_highest_stump(low_hill), 1.4, 0.3)
	assert_almost_eq(_highest_stump(high_hill), 3.0, 0.3)
	assert_true(
		_pieces(high_hill, true).all(
			func(piece: BreakablePiece) -> bool: return _box(piece).position.y > 3.0 - TOLERANCE
		),
		"what comes off starts at the blade"
	)


func test_a_narrow_cut_down_one_flank_spares_the_other() -> void:
	var hill: FracturedBuilding = await _hill(Vector3.ZERO)
	var far_flank: Array[BreakablePiece] = _pieces(hill, false).filter(
		func(piece: BreakablePiece) -> bool: return _box(piece).end.x < -2.0
	)
	var far_tops: Array = far_flank.map(
		func(piece: BreakablePiece) -> float: return _box(piece).end.y
	)

	Destruction.strike(_cut_along(Vector3(3.5, 1.4, 0.0), 1.0), _stage)

	assert_gt(_pieces(hill, true).size(), 0, "the near flank is cut")
	assert_gt(far_flank.size(), 0)
	assert_eq(
		far_flank.map(func(piece: BreakablePiece) -> float: return _box(piece).end.y),
		far_tops,
		"the far flank keeps its full height"
	)


func test_a_blast_at_one_end_takes_only_what_is_near_and_above_it() -> void:
	var hill: FracturedBuilding = await _hill(Vector3.ZERO)
	var far_end: Array[BreakablePiece] = _pieces(hill, false).filter(
		func(piece: BreakablePiece) -> bool: return _box(piece).position.z > 4.0
	)

	Destruction.strike(Impact.new(Vector3(0.0, 0.0, -13.0), Vector3.BACK, 7.0, STRONG), _stage)

	assert_gt(_pieces(hill, true).size(), 0, "the end near the blast is blown off")
	assert_gt(far_end.size(), 0)
	assert_false(far_end.any(func(piece: BreakablePiece) -> bool: return piece.is_loose))
	assert_true(
		_pieces(hill, false).all(
			func(piece: BreakablePiece) -> bool: return _box(piece).position.y < TOLERANCE
		),
		"what stays is still standing on the ground"
	)


func test_the_grass_goes_with_the_half_it_grows_on() -> void:
	var hill: GrassyHill = GrassyHill.new()
	var sown: int
	var tops: Array[BreakablePiece]
	var stumps: Array[BreakablePiece]

	hill.model = HILL
	hill.sliced_sections = PackedStringArray(["Hill"])
	_stage.add_child(hill)
	sown = _tufts_of(_pieces(hill, false)).size()
	await wait_physics_frames(2)
	Destruction.strike(_cut_along(Vector3(0.0, 2.0, 0.0), 12.0), _stage)
	tops = _pieces(hill, true)
	stumps = _pieces(hill, false)

	assert_gt(sown, 1500, "the hill is covered in grass")
	assert_gt(_tufts_of(tops).size(), 50, "the top leaves with its grass")
	assert_between(
		_tufts_of(tops).size() + _tufts_of(stumps).size(),
		int(sown * 0.99),
		sown,
		"no tuft is doubled, and only the ones on trimmed slivers are lost"
	)
	assert_gt(_tufts_of(tops).min(), 2.0 - TOLERANCE, "grass above the blade leaves")
	assert_lt(_tufts_of(stumps).max(), 2.0 + PlaneSlicer.MIN_SLIVER, "the rest stays")


## O corte riscado em dois trechos partia o morro todo na lâmina do primeiro trecho que pegava o
## meio dele: o topo saía reto, não com a forma do risco.
func test_a_cut_drawn_in_two_parts_leaves_each_side_at_its_own_blade() -> void:
	var hill: FracturedBuilding = await _hill(Vector3.ZERO)
	var low: Impact = _cut_along(Vector3(-5.5, 1.4, 0.0), 6.0)
	var high: Impact = _cut_along(Vector3(6.0, 3.0, 0.0), 6.0)
	var parts: Array[Impact] = [low, high]
	var arrived: Impact = _cut_along(Vector3(-5.5, 1.4, 0.0), 6.0)
	var left_stumps: Array
	var right_stumps: Array

	arrived.whole = low
	arrived.parts = parts
	Destruction.strike(arrived, _stage)
	left_stumps = _pieces(hill, false).filter(_is_beside.bind(-2.0))
	right_stumps = _pieces(hill, false).filter(_is_beside.bind(2.0))

	assert_gt(_pieces(hill, true).size(), 5, "the top comes off")
	assert_almost_eq(_top_of(left_stumps), 1.4, 0.3, "the low part leaves the left low")
	assert_almost_eq(_top_of(right_stumps), 3.0, 0.3, "the high part leaves the right high")


func _is_beside(piece: BreakablePiece, side: float) -> bool:
	return _box(piece).get_center().x * signf(side) > absf(side)


func _top_of(pieces: Array) -> float:
	return pieces.map(func(piece: BreakablePiece) -> float: return _box(piece).end.y).max()


func _hill(at: Vector3) -> FracturedBuilding:
	var hill: FracturedBuilding = FracturedBuilding.new()

	hill.model = HILL
	hill.linked_sections = []
	hill.sliced_sections = ["Hill"]
	hill.position = at
	_stage.add_child(hill)
	await wait_physics_frames(2)

	return hill


## Lâmina deitada correndo ao longo da crista (eixo Z) na altura de point.
func _cut_along(point: Vector3, half_width: float) -> Impact:
	var impact: Impact = Impact.new(
		point - Vector3(0.0, 0.0, HILL_REACH),
		Vector3.BACK,
		BLADE_THICKNESS,
		STRONG,
		HILL_REACH * 2.0
	)

	impact.half_width = half_width

	return impact


func _highest_stump(hill: FracturedBuilding) -> float:
	var tops: Array = _pieces(hill, false).map(
		func(piece: BreakablePiece) -> float: return _box(piece).end.y
	)

	return tops.max()


func _pieces(hill: FracturedBuilding, loose: bool) -> Array[BreakablePiece]:
	var found: Array[BreakablePiece] = []

	found.assign(hill.find_children("*", "BreakablePiece", true, false))

	return found.filter(func(piece: BreakablePiece) -> bool: return piece.is_loose == loose)


func _box(piece: BreakablePiece) -> AABB:
	return piece.global_transform * piece.local_bounds()


## Altura de cada tufo dos pedaços, no mundo.
func _tufts_of(pieces: Array[BreakablePiece]) -> Array[float]:
	var heights: Array[float] = []

	for piece in pieces:
		var view: MultiMeshInstance3D = piece.get_node_or_null(GrassyHill.TUFTS_NAME)

		if view != null:
			heights.append_array(_tuft_heights(view))

	return heights


func _tuft_heights(view: MultiMeshInstance3D) -> Array[float]:
	var buffer: PackedFloat32Array = view.get_meta(GrassyHill.TUFTS_META)
	var heights: Array[float] = []

	for first in range(0, buffer.size(), GrassCover.FLOATS_PER_INSTANCE):
		var spot: Vector3 = Vector3(buffer[first + 3], buffer[first + 7], buffer[first + 11])

		heights.append((view.global_transform * spot).y)

	return heights
