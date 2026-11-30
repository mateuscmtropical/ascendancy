extends GutTest

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")
const WALL_DISTANCE: float = 8.0
const FLIGHT_WAIT_SECONDS: float = 0.5

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	for mark in get_tree().get_nodes_in_group(ScorchMark.GROUP):
		mark.remove_from_group(ScorchMark.GROUP)
		mark.free()


func test_a_bigger_blast_leaves_a_bigger_mark() -> void:
	var small: Vector3 = ScorchMark.size_for(1.0)
	var big: Vector3 = ScorchMark.size_for(4.0)

	assert_gt(big.x, small.x * 3.0)
	assert_eq(big.x, big.z, "a round mark")
	assert_gte(ScorchMark.size_for(0.1).y, ScorchMark.MIN_DEPTH, "deep enough to reach the surface")


func test_the_mark_lies_flat_on_any_surface() -> void:
	var normals: Array[Vector3] = [Vector3.UP, Vector3.BACK, Vector3(1, 1, 0).normalized()]

	for normal in normals:
		var basis: Basis = ScorchMark.basis_for(normal, 1.3)

		assert_almost_eq(basis.y.normalized().dot(normal), 1.0, 0.001, "projects into the surface")
		assert_almost_eq(basis.determinant(), 1.0, 0.001, "no shear, no mirror")


func test_the_embers_cool_down_to_dark() -> void:
	var fresh: float = ScorchMark.glow_for(0.0)
	var half: float = ScorchMark.glow_for(ScorchMark.GLOW_SECONDS * 0.5)

	assert_eq(fresh, ScorchMark.GLOW_ENERGY)
	assert_between(half, 0.0, fresh)
	assert_eq(ScorchMark.glow_for(ScorchMark.GLOW_SECONDS), 0.0)
	assert_lt(ScorchMark.GLOW_SECONDS, ScorchMark.LINGER_SECONDS, "the char outlives the glow")


func test_marks_never_pile_up_past_the_budget() -> void:
	for index in ScorchMark.MAX_MARKS + 5:
		ScorchMark.place(_stage, Vector3(index, 0, 0), Vector3.UP, 1.0)

	await wait_physics_frames(1)

	assert_eq(get_tree().get_nodes_in_group(ScorchMark.GROUP).size(), ScorchMark.MAX_MARKS)


func test_a_fireball_on_a_wall_scorches_its_face() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var marks: Array[Node]

	_add_wall(Vector3(0, 0, WALL_DISTANCE))
	_stage.add_child(ball)
	ball.global_position = Vector3.UP * 1.5
	await wait_physics_frames(2)
	ball.launch(Vector3.BACK, 800.0, null)
	await wait_seconds(FLIGHT_WAIT_SECONDS)
	marks = get_tree().get_nodes_in_group(ScorchMark.GROUP)

	assert_eq(marks.size(), 1)
	assert_almost_eq((marks[0] as Decal).global_position.z, WALL_DISTANCE - 0.5, 0.05)
	assert_almost_eq((marks[0] as Decal).global_basis.y.normalized().z, -1.0, 0.01, "faces back")


func test_a_fireball_bursting_in_the_air_leaves_no_mark() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()

	_stage.add_child(ball)
	await wait_physics_frames(2)
	ball.launch(Vector3.UP, 300.0, null)
	ball.explode(ball.global_position, Vector3.DOWN, null)

	assert_eq(get_tree().get_nodes_in_group(ScorchMark.GROUP).size(), 0)


func test_a_cleave_shakes_harder_with_energy_but_less_than_a_blast() -> void:
	var weak: float = CleaveEffect.hit_shake_energy(CleaveSpell.MIN_ENERGY)
	var strong: float = CleaveEffect.hit_shake_energy(CleaveSpell.MAX_ENERGY)

	assert_gt(Destruction.loudness_of(strong), Destruction.loudness_of(weak) * 2.0)
	assert_lt(strong, CleaveSpell.MAX_ENERGY)


func test_rock_smoke_trails_fit_their_particle_budget() -> void:
	var debris: BlastDebris = BlastDebris.new()

	_stage.add_child(debris)
	debris.play(20.0, 1.5)

	assert_lte(BlastDebris.trail_puffs_alive(), BlastDebris.TRAIL_BUDGET)
	assert_ne(debris.get_child(0).get(&"sub_emitter"), NodePath(), "each rock drags a trail")


func _add_wall(center: Vector3) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(6.0, 4.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = center + Vector3.UP * 2.0
	_stage.add_child(wall)
