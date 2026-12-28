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


func _run_on(degrees: float, conveyor: Vector3) -> void:
	_floor = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 0.8, 100.0)
	collision.shape = box
	collision.position.y = -box.size.y / 2.0
	_floor.add_child(collision)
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
