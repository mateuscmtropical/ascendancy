extends GutTest
## The stride is measured after the physics step: not the requested speed on a slope, not the
## magnitude of the 3D velocity on a descent, and not motion supplied by the floor.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const SAMPLE_TICKS: int = 30
const SPEED_TOLERANCE: float = 0.025
const PACE_TOLERANCE: float = 0.002

var _body: PlayerController
var _floor: StaticBody3D


func after_each() -> void:
	Input.action_release(&"move_forward")


func test_running_uphill_uses_the_shorter_horizontal_distance() -> void:
	await _run_on(30.0, Vector3.ZERO)
	var observed: float = await _relative_horizontal_speed()

	assert_lt(observed, 4.2, "fixture: incline reduces achieved horizontal travel")
	_expect_stride(observed)


func test_running_downhill_does_not_count_the_vertical_drop() -> void:
	await _run_on(-30.0, Vector3.ZERO)
	var observed: float = await _relative_horizontal_speed()

	assert_gt(_body.get_real_velocity().length(), observed + 0.5, "fixture: descending")
	_expect_stride(observed)


func test_running_across_a_conveyor_does_not_count_the_ride() -> void:
	await _run_on(0.0, Vector3.RIGHT * 3.0)
	var observed: float = await _relative_horizontal_speed()

	assert_gt(_body.get_real_velocity().length(), observed + 0.4, "fixture: conveyor carries hero")
	_expect_stride(observed)


func test_the_swing_foot_keeps_its_ground_probe_on_an_unbroken_descent() -> void:
	await _run_on(-30.0, Vector3.ZERO)
	var model: CharacterModel = _body.get_node("CharacterModel")
	var feet: SlopeFeet = model.skeleton().get_node("SlopeFeet")
	var toes: Array[BoneAttachment3D] = []
	for bone: StringName in [&"ball_l", &"ball_r"]:
		var toe: BoneAttachment3D = BoneAttachment3D.new()
		toe.bone_name = bone
		model.skeleton().add_child(toe)
		toes.append(toe)
	var missing: int = 0
	var samples: int = 0
	var swing_samples: int = 0
	var swing_clearance: float = INF

	for frame in 180:
		await get_tree().physics_frame
		for ground in feet._found:
			# This is a single continuous -30 degree plane: it does not intermittently
			# become flat/missing just because the swinging foot extends behind the body.
			samples += 1
			if absf(ground.z - tan(deg_to_rad(30.0))) > 0.02:
				missing += 1

		# The original Jog_Fwd clip brings each trailing toe forward half a cycle apart.
		# It must still clear the actual hillside while the leg swings.
		for side in toes.size():
			var swing_at: float = 0.43 + side * 0.5
			if fposmod(model.animation_phase() - swing_at, 1.0) < 0.10:
				swing_samples += 1
				var height: float = _floor.global_basis.y.dot(toes[side].global_position)
				swing_clearance = minf(swing_clearance, height)

	assert_gt(swing_samples, 4)
	assert_gt(swing_clearance, 0.12, "the swing foot does not drag through the hillside")
	assert_eq(samples, 360)
	assert_eq(missing, 0, "the ground below either animated foot was never lost")


func test_an_actual_ledge_still_has_no_ground_beyond_its_edge() -> void:
	await _run_on(-30.0, Vector3.ZERO, 0.8, 0.35)
	var model: CharacterModel = _body.get_node("CharacterModel")
	var rig: Skeleton3D = model.skeleton()
	var feet: SlopeFeet = rig.get_node("SlopeFeet")
	var open_samples: int = 0
	var phantom_hits: int = 0
	var left_edge: float = -0.05

	for frame in 120:
		await get_tree().physics_frame
		for side in Footwork.LEGS.size():
			var ankle: Vector3 = (
				rig.get_bone_global_pose(rig.find_bone(Footwork.LEGS[side][2])).origin
			)
			var toe: Vector3 = (
				rig.get_bone_global_pose(rig.find_bone(Footwork.LEGS[side][3])).origin
			)
			var spot: Vector3 = rig.to_global((ankle + toe) * 0.5)
			if spot.x < left_edge - 0.02:
				open_samples += 1
				if not feet._ground_under(side, _body).is_zero_approx():
					phantom_hits += 1

	assert_true(_body.is_on_floor(), "the capsule stays on the ridge")
	assert_gt(open_samples, 10, "a foot extended beyond the actual rim")
	assert_eq(phantom_hits, 0, "an expected slope without a collision is still empty")


func _run_on(degrees: float, conveyor: Vector3, width: float = 60.0, offset_x: float = 0.0) -> void:
	_floor = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width, 0.8, 100.0)
	collision.shape = box
	collision.position.y = -box.size.y / 2.0
	_floor.add_child(collision)
	_floor.position.x = offset_x
	_floor.rotation.x = deg_to_rad(degrees)
	_floor.constant_linear_velocity = conveyor
	add_child_autofree(_floor)
	_body = PLAYER.instantiate()
	_body.position.y = 0.7
	add_child_autofree(_body)
	await wait_physics_frames(40)
	Input.action_press(&"move_forward")
	await wait_physics_frames(100)


## Independent of the values from CharacterBody.get_real_velocity()/get_platform_velocity():
## sample the world positions and subtract the known travel of the test floor.
func _relative_horizontal_speed() -> float:
	var start: Vector3 = _body.global_position
	var tick: int = Engine.get_physics_frames()

	for frame in SAMPLE_TICKS:
		await get_tree().physics_frame

	var elapsed: float = float(Engine.get_physics_frames() - tick) / Engine.physics_ticks_per_second
	var travel: Vector3 = (
		(_body.global_position - start) / elapsed - _floor.constant_linear_velocity
	)
	return Vector2(travel.x, travel.z).length()


func _expect_stride(observed: float) -> void:
	var model: CharacterModel = _body.get_node("CharacterModel")
	var steps: StrideTree = model.get_node("StrideTree")
	var clock: AnimationPlayer = model.get_node("AnimationPlayer")

	assert_true(_body.is_on_floor() and steps.active)
	assert_almost_eq(float(steps.get(StrideTree.SPACE_PARAMETER)), observed, SPEED_TOLERANCE)
	assert_almost_eq(
		clock.speed_scale, StrideTree.pace_at(PlayerController.Stance.RUN, observed), PACE_TOLERANCE
	)
