extends GutTest
## The dash of the hero (owner, 30/12: "tipo dmc ou genshin"): he drops, kicks off and holds one
## long low stride (tools_src/hero_dash.py) while he covers the way (PlayerDodge).

const LIBRARY: AnimationLibrary = preload("res://art/animations/hero_dash.glb")
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEAD_STANDING: float = 1.57
const STEP: float = 1.0 / 60.0
## The held stride (s of the clip).
const HELD: Vector2 = Vector2(0.165, 0.28)

var _player: PlayerController
var _dodge: PlayerDodge
var _model: CharacterModel


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_dodge = _player.get_node(^"PlayerDodge")
	_model = _player.get_node(^"CharacterModel")
	await wait_physics_frames(3)


func test_every_grip_has_its_dash_and_none_of_them_is_a_roll() -> void:
	var clips: Array = WeaponPoses.ROLL_BY_HOLD.values() + [PlayerDodge.ROLL_ANIMATION]

	for clip: StringName in clips:
		var dash: Animation = LIBRARY.get_animation(String(clip).get_file())

		assert_not_null(dash, clip)
		assert_almost_eq(dash.length, PlayerDodge.ROLL_SECONDS, 0.02, clip)


func test_he_drops_and_then_holds_one_long_stride() -> void:
	var player: AnimationPlayer = _model._animation_player

	for clip: StringName in WeaponPoses.ROLL_BY_HOLD.values() + [PlayerDodge.ROLL_ANIMATION]:
		player.play(clip, 0.0)
		assert_lt(_bone("Head", 0.055).y, HEAD_STANDING * 0.68, "%s: drops" % clip)

		for second: float in [HELD.x, 0.21, HELD.y]:
			var back: Vector3 = _bone("foot_r", second)
			var front: Vector3 = _bone("calf_l", second)

			assert_lt(_bone("pelvis", second).y, 0.82, "%s: low at %.2f" % [clip, second])
			assert_gt(front.z - back.z, 0.8, "%s: long at %.2f" % [clip, second])
			assert_gt(_bone("Head", second).z, 0.25, "%s: thrown ahead at %.2f" % [clip, second])
			assert_gt(_bone("Head", second).y, 1.05, "%s: head up at %.2f" % [clip, second])


func test_he_bursts_after_gathering_and_leaves_at_the_speed_of_the_sprint() -> void:
	var speeds: Array[float] = []

	for frame in roundi(PlayerDodge.ROLL_SECONDS / STEP):
		var share: float = frame * STEP / PlayerDodge.ROLL_SECONDS
		var gone: float = (
			PlayerDodge._covered_at(share + STEP / PlayerDodge.ROLL_SECONDS)
			- PlayerDodge._covered_at(share)
		)

		speeds.append(gone * PlayerDodge.ROLL_DISTANCE / STEP)

	var sprint: float = PlayerController.SPEED_BY_STANCE[PlayerController.Stance.SPRINT]
	var out: int = roundi(PlayerDodge.RELEASE_SHARE * PlayerDodge.ROLL_SECONDS / STEP)

	assert_gt(speeds.max(), sprint * 2.5)
	assert_lt(speeds.find(speeds.max()), 6, "in the first tenth of a second")
	assert_almost_eq(speeds[out], sprint, 1.5, "no jolt into the sprint")


func test_the_stride_is_out_of_reach_until_it_is_over() -> void:
	assert_almost_eq(
		PlayerDodge.INVULNERABLE_SECONDS,
		PlayerDodge.RELEASE_SHARE * PlayerDodge.ROLL_SECONDS,
		0.001
	)


func test_bodies_of_light_stay_behind_and_go_away() -> void:
	var trail: DashTrail = _dodge._trail

	_dodge.start(Vector3.RIGHT)
	await wait_seconds(0.24)

	var seen: Array = trail._echoes.filter(func(echo: DashEcho) -> bool: return echo.visible)

	assert_eq(seen.size(), DashTrail.ECHO_SECONDS.size())

	for echo: DashEcho in seen:
		assert_lt(echo.global_position.x, _player.global_position.x - 0.5, "behind him")
		assert_gt(echo._parts.size(), 0)

	await wait_seconds(1.0)

	assert_false(trail.is_processing(), "asleep out of the dash")
	assert_true(trail._echoes.all(func(echo: DashEcho) -> bool: return not echo.visible))


## On the diagonal the threads of air crossed his waist: the shader keeps them off the body it is
## told about, so it has to know where he is until the last of them is gone.
func test_the_air_knows_where_he_is() -> void:
	var trail: DashTrail = _dodge._trail
	var skeleton: Skeleton3D = _model.skeleton()
	var hips: int = skeleton.find_bone(&"pelvis")
	var from: Vector3 = _player.global_position
	var frames: int = 0

	_dodge.start(Vector3(1.0, 0.0, 1.0).normalized())

	while trail.is_processing():
		# now, and not at the step before: at first he goes 40 cm in each
		trail._process(0.0)

		var told: Vector3 = trail._air_paint.get_shader_parameter(&"hero")

		assert_almost_eq(
			told, skeleton.to_global(skeleton.get_bone_global_pose(hips).origin), Vector3.ONE * 0.02
		)
		frames += 1
		await wait_process_frames(1)

	assert_gt(frames, 20)
	assert_gt(_player.global_position.distance_to(from), PlayerDodge.ROLL_DISTANCE * 0.9)


## Scraping along a wall he goes aside from the way he threw himself: the threads were laid farther
## and farther ahead of him, twice as many of them in each frame, until the game froze (2027-01-01).
func test_scraping_along_a_wall_the_threads_of_air_stay_with_him() -> void:
	var trail: DashTrail = _dodge._trail
	var wall: StaticBody3D = StaticBody3D.new()
	var face: CollisionShape3D = CollisionShape3D.new()
	var apart: float = 0.0
	var aside: float = 0.0

	face.shape = WorldBoundaryShape3D.new()
	wall.add_child(face)
	wall.rotation.z = PI * 0.5
	wall.position.x = 0.8
	add_child_autofree(wall)
	await wait_physics_frames(2)
	_dodge.start(Vector3(1.0, 0.0, 0.8).normalized())

	# no longer than that: it would be the freeze itself
	while _dodge.is_rolling() and apart < 1.0:
		await wait_physics_frames(1)

		if trail._left > 0:
			apart = maxf(apart, trail._last_at.distance_to(_player.global_position))
			aside = _player.global_position.cross(trail._way).length()

	_dodge.set_physics_process(false)
	assert_gt(aside, 0.5, "the wall sent him aside")
	assert_lt(apart, DashTrail.THREAD_EVERY + 0.01, "metres from him to the last thread")


func test_the_camera_falls_behind_and_comes_back() -> void:
	var camera: PlayerCamera = _player.get_node(^"CameraYaw")
	var fov: float = camera.lens().fov

	_dodge.start(Vector3.RIGHT)
	await wait_seconds(0.2)

	assert_lt(camera.rush.lag.x, -0.3)
	assert_gt(camera.lens().fov, fov + 3.0)

	await wait_seconds(1.4)

	assert_eq(camera.rush.lag, Vector3.ZERO)
	assert_almost_eq(camera.lens().fov, fov, 0.01)


## Where a bone is at second of the clip that plays, in the axes of the body.
func _bone(bone: String, second: float) -> Vector3:
	var skeleton: Skeleton3D = _model.skeleton()

	_model._animation_player.seek(second, true)

	return (
		_model.global_transform.affine_inverse()
		* skeleton.global_transform
		* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	)
