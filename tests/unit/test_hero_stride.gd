extends GutTest
## The hero's legs by the real speed (StrideTree) and the feel of his movement (MotionTuning): the
## foot on the ground does not slide, one gait goes into the other in step, a blow or a jump gets
## the body at once, and the ground, the air and the turns keep the owner's numbers.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TUNING: MotionTuning = HeroMotion.TUNING
const STEP_SECONDS: float = 1.0 / 60.0
## Lower than this (m) the ball of the foot is on the ground.
const ON_THE_GROUND: float = 0.055
const SWORD_METRES: float = 0.95
const FEET: Array[StringName] = [&"ball_l", &"ball_r"]

var _player: PlayerController
var _model: CharacterModel
var _tree: StrideTree
var _feet: Dictionary[StringName, BoneAttachment3D] = {}


func after_each() -> void:
	for action in [&"move_forward", &"move_right", &"sprint", &"walk", &"jump"]:
		Input.action_release(action)


func test_the_cycle_covers_the_ground_at_every_speed() -> void:
	var last: float = 0.0

	for speed: float in [1.6, 2.5, 4.0, 5.2, 7.0, 8.2, 9.5]:
		var ground: float = speed * StrideTree.cycle_at(speed)

		assert_between(ground, 1.3, 6.5, "metres of a cycle at %.1f m/s" % speed)
		assert_gte(ground, last, "longer steps the faster he goes")
		last = ground

	assert_between(StrideTree.cycle_at(0.0), 0.5, 2.0, "a body that stands still has a pace")
	assert_eq(StrideTree.pace_at(PlayerController.Stance.IDLE, 3.0), 0.0)


func test_the_foot_on_the_ground_does_not_slide_in_the_run() -> void:
	await _spawn()
	Input.action_press(&"move_forward")
	await wait_physics_frames(70)

	assert_true(_tree.active)
	assert_lt(await _slide_share(3), 0.09, "of the speed of the body")


## The old clips leapt: a quarter of a second in the air at every step, the head 18 cm up and down.
func test_he_runs_and_sprints_near_the_ground() -> void:
	await _spawn()
	Input.action_press(&"move_forward")
	await wait_physics_frames(70)

	assert_between(StrideTree.cycle_at(_speed()), 0.62, 0.78, "seconds of a stride of the run")
	await _stays_low("the run", 0.42)

	Input.action_press(&"sprint")
	await wait_physics_frames(60)

	assert_between(StrideTree.cycle_at(_speed()), 0.5, 0.65, "and of the sprint")
	await _stays_low("the sprint", 0.32)


## The sword stood straight up with that hand ahead and its point went into his mouth.
func test_the_sword_keeps_off_the_face() -> void:
	var skeleton: Skeleton3D
	var nearest: float = INF

	await _spawn()
	skeleton = _model.skeleton()
	_player.get_node("WeaponHands").toggle_drawn()
	await wait_physics_frames(100)
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)

	assert_eq(_model.current_animation(), &"melee/Run_Armed")

	for frame in 50:
		await skeleton.skeleton_updated

		var hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("hand_r"))
		var head: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
		var middle: Vector3 = head * (Vector3.UP * 0.1)
		var on_blade: Vector3 = Geometry3D.get_closest_point_to_segment(
			middle, hand.origin, hand * (Vector3.BACK * SWORD_METRES)
		)

		nearest = minf(nearest, middle.distance_to(on_blade))

	assert_gt(nearest, 0.2, "metres from the middle of the head to the blade")


func test_the_steps_blend_by_the_ground_speed_not_the_fall() -> void:
	await _spawn()
	Input.action_press(&"walk")
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)

	assert_almost_eq(_blend(), 1.6, 0.05, "the walk")

	Input.action_release(&"walk")
	await wait_physics_frames(6)

	assert_between(_blend(), 1.7, 5.0, "in between while he speeds up")

	await wait_physics_frames(60)

	assert_almost_eq(_blend(), 5.2, 0.05, "the run")

	Input.action_press(&"sprint")
	await wait_physics_frames(60)

	assert_almost_eq(_blend(), 8.2, 0.1, "the sprint")


func test_running_into_a_wall_keeps_the_body_whole() -> void:
	var animation: AnimationPlayer
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	await _spawn()
	animation = _model.get_node("AnimationPlayer")
	box.size = Vector3(6.0, 4.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0.0, 2.0, -1.2)
	add_child_autofree(wall)
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)

	assert_lt(_speed(), 0.1, "the wall stops him")
	assert_between(animation.speed_scale, 0.1, 3.0, "a pace, not infinity")

	Input.action_release(&"move_forward")
	await wait_physics_frames(30)

	assert_true(_feet[&"ball_l"].global_position.is_finite(), "no broken bones after it")


func test_a_change_of_gait_keeps_the_feet_in_step() -> void:
	var before: float
	var after: float

	await _spawn()
	Input.action_press(&"move_forward")
	await wait_physics_frames(70)
	before = _model.animation_phase() - StrideTree.PHASES[StrideTree.Point.RUN]
	Input.action_press(&"sprint")
	await wait_until(func() -> bool: return _model.current_animation() == &"ual1/Sprint", 1.0)
	after = _model.animation_phase() - StrideTree.PHASES[StrideTree.Point.SPRINT]

	assert_almost_eq(angle_difference(before * TAU, after * TAU) / TAU, 0.04, 0.06)


func test_another_clip_takes_the_body_from_the_steps() -> void:
	await _spawn()
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)

	assert_true(_tree.active)

	Input.action_press(&"jump")
	await wait_physics_frames(4)

	assert_false(_player.is_on_floor())
	assert_false(_tree.active, "the jump has the body")


func test_a_hit_freeze_holds_the_steps() -> void:
	var animation: AnimationPlayer
	var held: float

	await _spawn()
	animation = _model.get_node("AnimationPlayer")
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)
	animation.active = false
	held = _step_seconds()
	await wait_process_frames(4)

	assert_eq(_step_seconds(), held)

	animation.active = true
	await wait_process_frames(4)

	assert_ne(_step_seconds(), held, "and they go on")


func test_he_stops_faster_than_he_starts() -> void:
	var starting: int
	var stopping: int

	await _spawn()
	Input.action_press(&"move_forward")
	starting = await _frames_until(func() -> bool: return _speed() > 5.2 * 0.9)
	await wait_physics_frames(40)
	Input.action_release(&"move_forward")
	stopping = await _frames_until(func() -> bool: return _speed() < 5.2 * 0.1)

	assert_lt(stopping, starting)
	assert_lt(TUNING.stop_seconds, TUNING.start_seconds)


func test_the_body_turns_over_some_frames() -> void:
	var yaw: float
	var first: float

	await _spawn()
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)
	yaw = _model.global_rotation.y
	Input.action_release(&"move_forward")
	Input.action_press(&"move_right")
	await wait_physics_frames(2)
	first = absf(angle_difference(yaw, _model.global_rotation.y))
	await wait_physics_frames(40)

	assert_lt(first, deg_to_rad(50.0), "not at once")
	assert_almost_eq(absf(angle_difference(yaw, _model.global_rotation.y)), PI / 2.0, 0.05)


func test_a_roll_to_the_side_turns_the_body_over_some_frames() -> void:
	var dodge: PlayerDodge
	var yaw: float

	await _spawn()
	dodge = _player.find_children("*", "PlayerDodge", true, false)[0]
	yaw = _model.global_rotation.y
	dodge.start(_model.global_basis.x)

	assert_almost_eq(_model.global_rotation.y, yaw, 0.001, "not in the frame it starts")

	await wait_physics_frames(12)

	assert_almost_eq(absf(angle_difference(yaw, _model.global_rotation.y)), PI / 2.0, 0.05)


func test_he_falls_harder_than_he_rises() -> void:
	assert_between(TUNING.rise_gravity, 20.0, 28.0)
	assert_between(TUNING.fall_gravity, 20.0, 28.0)
	assert_gt(TUNING.fall_gravity, TUNING.rise_gravity)


func test_a_jump_right_after_the_edge_still_comes_out() -> void:
	await _spawn()
	await _walk_off_the_ground(3)
	Input.action_press(&"jump")
	await wait_physics_frames(3)

	assert_gt(_player.velocity.y, 0.0, "within the coyote time")


func test_a_jump_too_long_after_the_edge_does_not() -> void:
	await _spawn()
	await _walk_off_the_ground(12)
	Input.action_press(&"jump")
	await wait_physics_frames(3)

	assert_lt(_player.velocity.y, 0.0)


func test_the_jump_does_not_come_out_twice() -> void:
	var highest: float

	await _spawn()
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	Input.action_release(&"jump")
	await wait_physics_frames(1)
	highest = _player.velocity.y
	Input.action_press(&"jump")
	await wait_physics_frames(3)

	assert_lt(_player.velocity.y, highest, "no second jump in the air")


func test_a_jump_asked_waits_less_in_the_air_than_in_combat() -> void:
	var fighter: UnarmedFighter

	await _spawn()
	fighter = _player.get_node("UnarmedFighter")

	assert_almost_eq(fighter.windows.jump_buffer_seconds(true), 0.12, 0.0001)
	assert_almost_eq(fighter.windows.jump_buffer_seconds(false), 0.10, 0.0001)


func _spawn() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = PLAYER_SCENE.instantiate()
	# A final sample can still be inside Skeleton3D.skeleton_updated at teardown.
	add_child_autoqfree(_player)
	_model = _player.get_node("CharacterModel")

	for bone in FEET:
		_feet[bone] = BoneAttachment3D.new()
		_feet[bone].bone_name = bone
		_model.skeleton().add_child(_feet[bone])

	await wait_physics_frames(60)
	_tree = _model.get_node("StrideTree")


## The ground goes from under him, that many physics frames ago.
func _walk_off_the_ground(frames: int) -> void:
	_player.global_position.y += 3.0
	await wait_physics_frames(frames)


## Over two strides a foot is down at least that share of the time, and the head keeps its height.
func _stays_low(gait: String, least_share: float) -> void:
	var head: int = _model.skeleton().find_bone("Head")
	var lowest: float = INF
	var highest: float = 0.0
	var down: int = 0
	var frames: int = roundi(StrideTree.cycle_at(_speed()) * 2.0 / STEP_SECONDS)

	for frame in frames:
		await _model.skeleton().skeleton_updated

		var height: float = _model.skeleton().get_bone_global_pose(head).origin.y

		lowest = minf(lowest, height)
		highest = maxf(highest, height)

		if FEET.any(
			func(foot: StringName) -> bool: return _feet[foot].global_position.y < ON_THE_GROUND
		):
			down += 1

	assert_gt(float(down) / frames, least_share, "%s: a foot on the ground" % gait)
	assert_lt(highest - lowest, 0.1, "%s: the head up and down (m)" % gait)


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _blend() -> float:
	return float(_tree.get(StrideTree.SPACE_PARAMETER))


func _step_seconds() -> float:
	return float(_tree.get("parameters/stride/run/clip/current_position"))


func _frames_until(is_done: Callable) -> int:
	for frame in 90:
		if is_done.call():
			return frame

		await get_tree().physics_frame

	return 90


## How much of the way of the body the feet on the ground slide, in that many cycles.
func _slide_share(cycles: int) -> float:
	var slid: Vector3 = Vector3.ZERO
	var walked: float = 0.0
	var last: Dictionary[StringName, Vector3] = {}
	var body: Vector3 = _model.global_position
	var seconds_left: float = StrideTree.cycle_at(_speed()) * cycles

	while seconds_left > 0.0:
		await _model.skeleton().skeleton_updated

		var step: float = body.distance_to(_model.global_position)

		body = _model.global_position
		seconds_left -= _model.get_process_delta_time()

		for foot in FEET:
			var point: Vector3 = _feet[foot].global_position
			var was: Vector3 = last.get(foot, Vector3.UP)

			if maxf(point.y, was.y) < ON_THE_GROUND:
				slid += point - was
				walked += step

			last[foot] = point

	assert_gt(walked, 0.3, "the feet did touch the ground")

	return Vector2(slid.x, slid.z).length() / maxf(walked, 0.01)
