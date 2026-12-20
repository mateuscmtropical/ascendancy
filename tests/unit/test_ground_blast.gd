extends GutTest
## As marcas no chão de qualquer magia de área, pelo raio do estouro.

const RADIUS: float = 12.0

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func test_the_impact_carries_the_radius_of_its_blast() -> void:
	var impact: Impact = GroundBlast.impact_at(Vector3.ZERO, RADIUS, 2400.0)

	assert_eq(impact.blast_radius, RADIUS)
	assert_almost_eq(impact.radius, RADIUS * GroundBlast.IMPACT_SHARE, 0.001)
	assert_eq(GroundBlast.radius_of(impact, _stage), RADIUS)


func test_a_plain_blow_is_no_blast() -> void:
	var blow: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 3.0, 2400.0)
	var blast: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 3.0, 2400.0)

	blast.blast_radius = RADIUS

	assert_eq(GroundBlast.radius_of(blow, _stage), 0.0)
	assert_false(blow.is_like(blast, 1.0), "a blast is not the same as a blow of the same size")


func test_a_blast_of_any_spell_opens_the_rings_on_the_plants() -> void:
	var hit: WildsFloraHit = WildsFloraHit.of_spell(
		GroundBlast.impact_at(Vector3.ZERO, RADIUS, 2400.0), _stage
	)

	assert_true(hit.has_zones())
	assert_almost_eq(hit.fire_reach, RADIUS * GroundBlast.FIRE_SHARE, 0.001)


func test_the_marks_have_the_size_of_the_blast() -> void:
	var ground: BlastGround = BlastGround.new()
	var blast: GroundBlast = GroundBlast.new(_stage)
	var target: Vector3 = Vector3(20.0, 0.0, 0.0)

	ground.add_to_group(&"blast_ground")
	ground.size = 80.0
	ground.vertices_per_meter = 2
	_stage.add_child(ground)
	_stage.add_child(blast)
	await wait_physics_frames(2)
	blast.mark(target, RADIUS)
	await wait_process_frames(GroundBlast.GROUND_SLICES * 2 + 4)

	assert_lt(ground.height_at(target), -0.5, "a crater where it fell")
	assert_gt(ground.burn_at(target + Vector3.RIGHT * RADIUS * 0.9), 0.1, "burnt out to the edge")
	assert_lt(ground.burn_at(target + Vector3.RIGHT * RADIUS * 1.6), 0.05, "and not beyond")
