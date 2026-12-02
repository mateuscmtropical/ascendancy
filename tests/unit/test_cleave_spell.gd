extends GutTest

const AHEAD: float = 8.0
const HILL: PackedScene = preload("res://art/destruction/sliced_hill.gltf")
const COTTAGE: PackedScene = preload("res://art/destruction/cottage.gltf")
const SLASH_WAIT_SECONDS: float = 0.9
## Um pedaço que esbarra no vizinho volta até essa velocidade (m/s) sem deixar de escorregar junto.
const JOSTLE_SPEED: float = 0.4

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func test_longer_charge_cuts_harder_and_farther() -> void:
	var tap: float = CleaveSpell.energy_for(0.0)
	var full: float = CleaveSpell.energy_for(CleaveSpell.FULL_CHARGE_SECONDS)

	assert_eq(tap, CleaveSpell.MIN_ENERGY)
	assert_eq(full, CleaveSpell.MAX_ENERGY)
	assert_eq(CleaveSpell.energy_for(10.0), full, "holding longer adds nothing")
	assert_gt(CleaveSpell.length_for(full), CleaveSpell.length_for(tap) * 1.3)


func test_a_tap_fizzles_without_a_cut() -> void:
	var spell: CleaveSpell = _spell()
	var cuts: Array[Impact] = []

	spell.cut.connect(func(impact: Impact) -> void: cuts.append(impact))
	await wait_physics_frames(2)
	spell.begin_charge()
	await wait_physics_frames(3)
	spell.release()
	await wait_seconds(SLASH_WAIT_SECONDS)

	assert_eq(cuts.size(), 0)


func test_full_cut_slices_a_wall_at_chest_height_and_spares_the_bottom_course() -> void:
	var spell: CleaveSpell = _spell()
	var ruin: BlockRuin = BlockRuin.new()
	var cuts: Array[Impact] = []
	var bottom_course: Array[Node]

	# Parede do portão de lado, para a lâmina cruzar pedra e não o vão da porta.
	ruin.plan = BlockRuin.Plan.GATE
	ruin.position = Vector3(-2.0, 0, AHEAD)
	_stage.add_child(ruin)
	spell.cut.connect(func(impact: Impact) -> void: cuts.append(impact))
	await wait_physics_frames(2)
	bottom_course = _low_pieces(_pieces(ruin, false))
	spell.begin_charge()
	spell.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(SLASH_WAIT_SECONDS)

	assert_eq(cuts.size(), CleaveSpell.SEGMENTS, "the blow arrives in steps along the blade")
	assert_gt(_pieces(ruin, true).size(), 3, "the cut breaks the wall it crosses")
	assert_gt(bottom_course.size(), 0)
	assert_false(
		bottom_course.any(func(piece: BreakablePiece) -> bool: return piece.is_loose),
		"the bottom course is below the blade"
	)


func test_the_blade_misses_what_is_past_its_edge() -> void:
	var spell: CleaveSpell = _spell()
	var crate: WoodenCrate = WoodenCrate.new()
	var edge: float = CleaveEffect.width_of(CleaveSpell.MAX_ENERGY) / 2.0 + CleaveSpell.CUT_RADIUS

	crate.position = Vector3(edge + 1.0, 0, AHEAD)
	_stage.add_child(crate)
	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(SLASH_WAIT_SECONDS)

	assert_eq(_pieces(crate, true).size(), 0, "a crate past the blade stays whole")


func test_cutting_along_the_hill_slides_the_top_off_one_way_above_the_blade() -> void:
	var spell: CleaveSpell = _spell()
	var hill: FracturedBuilding = FracturedBuilding.new()
	var loose: Array[Node]

	hill.model = HILL
	hill.linked_sections = []
	hill.sliced_sections = ["Hill"]
	hill.rotation.y = PI
	hill.position = Vector3(0, 0, 13.0)
	_stage.add_child(hill)
	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(SLASH_WAIT_SECONDS)
	loose = _pieces(hill, true)

	assert_gt(loose.size(), 5, "the top is cut loose")
	assert_gt(_pieces(hill, false).size(), 0, "the foot of the hill stays")
	assert_true(_slide_one_way(loose), "the top slides off to one side, not split both ways")
	assert_eq(
		_pieces(hill, false).filter(_stands_beside_the_blade).size(),
		0,
		"no column is left standing at the sides of the blade to hold the top"
	)


func test_a_full_cut_through_a_house_brings_the_roof_down() -> void:
	var spell: CleaveSpell = _spell()
	var cottage: FracturedBuilding = FracturedBuilding.new()
	var roof: Array[Node]

	cottage.model = COTTAGE
	cottage.position = Vector3(0, 0, AHEAD)
	_stage.add_child(cottage)
	await wait_physics_frames(2)
	roof = cottage.find_child("Section_WOOD_Roof", true, false).find_children(
		"*", "BreakablePiece", true, false
	)
	spell.begin_charge()
	spell.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(SLASH_WAIT_SECONDS)

	assert_gt(roof.size(), 0)
	assert_true(
		roof.all(func(piece: BreakablePiece) -> bool: return piece.is_loose),
		"the walls are cut across their whole breadth: nothing holds the roof"
	)


func _spell() -> CleaveSpell:
	var body: Node3D = Node3D.new()
	var spell: CleaveSpell = CleaveSpell.new()

	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


func _pieces(holder: Node, loose: bool) -> Array[Node]:
	var pieces: Array[Node] = holder.find_children("*", "BreakablePiece", true, false)

	return pieces.filter(func(piece: BreakablePiece) -> bool: return piece.is_loose == loose)


## Passa da altura da lâmina (com folga) na parte do morro que ela percorre inteira.
func _stands_beside_the_blade(piece: BreakablePiece) -> bool:
	var heights: Array = Array(piece.surfaces().positions()).map(
		func(point: Vector3) -> float: return (piece.global_transform * point).y
	)

	return piece.global_position.z < AHEAD * 2.0 and heights.max() > CleaveSpell.CUT_HEIGHT + 0.3


func _low_pieces(pieces: Array[Node]) -> Array[Node]:
	return pieces.filter(
		func(piece: BreakablePiece) -> bool:
			return piece.global_position.y < BlockRuin.COURSE_HEIGHT
	)


func _slide_one_way(pieces: Array[Node]) -> bool:
	var lead: Vector3 = (
		pieces
		. map(func(piece: BreakablePiece) -> Vector3: return piece.linear_velocity)
		. reduce(func(sum: Vector3, velocity: Vector3) -> Vector3: return sum + velocity)
	)
	var way: Vector3 = (lead * Vector3(1, 0, 1)).normalized()

	return pieces.all(
		func(piece: BreakablePiece) -> bool: return piece.linear_velocity.dot(way) > -JOSTLE_SPEED
	)
