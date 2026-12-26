extends GutTest
## On guard after a combo the body breathes over feet that stay, and a blow on the run leans into
## its way (BattleBreath, BodySway.drive).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP_SECONDS: float = 1.0 / 60.0


func test_blows_tire_and_rest_brings_the_breath_back() -> void:
	var breath: BattleBreath = autofree(BattleBreath.new())

	breath.tire(BattleBreath.TIRE_SECONDS * 0.5, true)

	assert_almost_eq(breath.effort, 0.5, 0.01)

	breath.tire(BattleBreath.REST_SECONDS, false)

	assert_eq(breath.effort, 0.0)


func test_a_travelling_blow_leans_forward_even_while_it_brakes() -> void:
	var sway: BodySway = BodySway.new()

	sway.drive = 1.0

	for step in 30:
		sway.advance(Vector2(0.0, -1.0), STEP_SECONDS)

	assert_gt(sway.lean.x, 0.1)


func test_the_standing_body_breathes_over_planted_feet() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var feet: Footwork
	var heights: Array[float] = []
	var stands: Array[Vector3] = []

	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(20)
	feet = HeroFeet.of(player.get_node("CharacterModel"))
	feet.breath.effort = 1.0
	feet.get_skeleton().skeleton_updated.connect(
		func() -> void:
			var skeleton: Skeleton3D = feet.get_skeleton()

			heights.append(skeleton.get_bone_global_pose(skeleton.find_bone("spine_03")).origin.z)
			stands.append(feet.planted_at(0))
	)
	await wait_physics_frames(80)

	assert_true(feet.breath.is_resting)
	assert_gt(heights.max() - heights.min(), 0.005, "the chest heaves")
	assert_lt(stands[0].distance_to(stands[-1]), 0.02, "the foot stays")


func test_an_armed_body_gathers_and_a_dead_one_stops() -> void:
	var skeleton: Skeleton3D = Skeleton3D.new()
	var breath: BattleBreath = BattleBreath.new()
	var sunk: float

	for bone: String in ["hips", "spine", "chest", "neck"]:
		skeleton.add_bone(bone)
		skeleton.set_bone_parent(skeleton.find_bone(bone), skeleton.get_bone_count() - 2)

	add_child_autofree(skeleton)
	skeleton.add_child(breath)
	breath.effort = 0.0

	for step in 60:
		skeleton.reset_bone_poses()
		breath.keep(0.06, 1.0)
		breath._process_modification_with_delta(STEP_SECONDS)

	sunk = skeleton.get_bone_pose_position(0).y

	assert_lt(sunk, -BattleBreath.GATHER_SINK * 0.9)

	for step in 60:
		breath._process_modification_with_delta(STEP_SECONDS)

	assert_false(breath.active, "no one told it to go on")
