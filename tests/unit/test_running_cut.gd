extends GutTest
## The feet of the hero when he cuts with speed in the body: out of a run and out of a dodge he
## brakes sliding in the lunge of the blow and does not trot to its end, the foot in the air goes on
## with him when the blow starts and in the frame it lands, and with the direction let go in the
## middle of a combo the two do not stay behind.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TICK: float = 1.0 / 60.0
## Long enough (physics frames) to be at full speed.
const RUN_FRAMES: int = 70
## Under this speed (m/s) he is over with it.
const STILL: float = 0.4
## With both feet behind him, as in a stride of the run, the closest is no further than this (m).
const MOST_BEHIND: float = 0.45
## A combo on the run: presses this many frames apart, and the direction let go in one of them.
const PRESS_FRAMES: int = 18
const LET_GO_FRAME: int = 38
const COMBO_FRAMES: int = 90
## What the body of a sprint covers in a frame (m), and when (s) the clip has the right foot in the
## air.
const WAY: float = 0.13
const IN_THE_AIR: float = 0.2

var _player: PlayerController
var _model: CharacterModel
var _fighter: UnarmedFighter
var _feet: Footwork
var _poser: MeleePoser
## How far (m) each foot is ahead of the hips where the last frame shows them.
var _ahead: Array[float] = [0.0, 0.0]


func after_each() -> void:
	for action: StringName in [&"move_forward", &"sprint"]:
		Input.action_release(action)


func test_the_running_cut_ends_sliding_and_not_trotting() -> void:
	await _spawn()
	Input.action_press(&"sprint")
	await _run()
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	await _until_the_strike()

	assert_eq(_fighter.current_move(), FighterMoves.Move.SLASH_RUNNING)
	Input.action_release(&"move_forward")

	var slid: Array[int] = await _slide_to_a_stop()

	assert_gt(slid[0], 6, "frames of the brake")
	assert_eq(slid[1], 0, "frames with a foot in a step of its own")
	assert_gt(_ahead.max(), 0.2, "metres of the front foot ahead of him")


func test_out_of_a_dodge_he_slides_too() -> void:
	await _spawn()
	await _run()
	_fighter.is_rolling = true
	_fighter.is_rolling = false
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	Input.action_release(&"move_forward")
	await wait_physics_frames(1)

	assert_eq(_fighter.current_move(), FighterMoves.Move.SLASH_ROLL)

	var slid: Array[int] = await _slide_to_a_stop()

	assert_gt(slid[0], 6, "frames of the brake")
	assert_eq(slid[1], 0, "frames with a foot in a step of its own")


## They were dragged 75 cm behind him for half a second.
func test_with_the_direction_let_go_the_feet_run_on_with_him() -> void:
	var furthest: float = 0.0

	await _spawn()
	Input.action_press(&"sprint")
	await _run()

	for frame in COMBO_FRAMES:
		if frame % PRESS_FRAMES == 0:
			_fighter.request_attack(UnarmedFighter.Attack.SLASH)

		if frame == LET_GO_FRAME:
			Input.action_release(&"move_forward")
			Input.action_release(&"sprint")

		await get_tree().physics_frame
		furthest = minf(furthest, _ahead.max())

	assert_gt(furthest, -MOST_BEHIND, "metres of the foot closest to him, ahead of the hips")


## Out of the run the feet are the clip's until the blow takes them: the one in the air was thrown
## half a metre back, by where it had been in the blow before.
func test_a_foot_already_in_the_air_goes_on_with_the_clip() -> void:
	var feet: Footwork = _feet_in_the_air()
	var place: float = feet.planted_at(1).z

	_go(feet, WAY, TICK)

	assert_almost_eq(feet.planted_at(1).z, place + WAY, 0.001, "metres")


## The blow that lands asks for the pose of the body once more, in a frame that already had it: the
## way of the body in that frame was lost to the foot in the air, that stayed 14 cm behind.
func test_a_pass_of_no_time_takes_nothing_from_a_foot_in_the_air() -> void:
	var feet: Footwork = _feet_in_the_air()
	var place: float = feet.planted_at(1).z

	_go(feet, WAY, TICK)
	_go(feet, WAY, 0.0)
	_go(feet, 0.0, TICK)

	assert_almost_eq(feet.planted_at(1).z, place + WAY * 2.0, 0.001, "metres")


func test_a_foot_the_clip_puts_down_has_landed() -> void:
	var feet: Footwork = _feet_in_the_air()

	_go(feet, WAY, TICK)
	watch_signals(feet)
	_go(feet, WAY, TICK, MoveTimes.STRIKE_SECONDS_BY_MOVE[FighterMoves.Move.SLASH_RUNNING])

	assert_signal_emit_count(feet, "landed", 1)


## The feet of a body in the middle of a stride of the running cut, the right one in the air.
func _feet_in_the_air() -> Footwork:
	var feet: Footwork = Footwork.new()

	_poser = MeleePoser.new()
	add_child_autofree(_poser)
	_poser._skeleton.add_child(feet)
	feet.leans_alone = true
	feet.clip_steps.is_on = true
	feet.clip_steps.lifted = HeroFeet.STEPS_OVER - CharacterModel.SOLE_LIFT
	feet.clip_steps.fastest = HeroFeet.STEPS_FASTEST
	_poser.pose(&"flow/Run_Slash", IN_THE_AIR)
	feet.hold()

	return feet


## The body goes that far (m) and its feet are asked for once, for that long (s), at that moment of
## the clip.
func _go(feet: Footwork, metres: float, seconds: float, moment: float = IN_THE_AIR) -> void:
	_poser.pose(&"flow/Run_Slash", moment)
	_poser.position.z += metres
	feet._process_modification_with_delta(seconds)


func _spawn() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	# A final sample can still be inside Skeleton3D.skeleton_updated at teardown.
	add_child_autoqfree(_player)
	_fighter = _player.get_node(^"UnarmedFighter")
	_model = _player.get_node(^"CharacterModel")
	await wait_physics_frames(10)
	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(30)
	_feet = HeroFeet.of(_model)
	_model.skeleton().skeleton_updated.connect(_measure)


func _run() -> void:
	Input.action_press(&"move_forward")
	await wait_physics_frames(RUN_FRAMES)


func _until_the_strike() -> void:
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[_fighter.current_move()]

	while _fighter.is_attacking() and _fighter.move_seconds() < strike:
		await get_tree().physics_frame


## Until he stands: the frames it took, and in how many of them a foot was in a step.
func _slide_to_a_stop() -> Array[int]:
	var frames: Array[int] = [0, 0]

	while _fighter.is_attacking() and _player.velocity.length() > STILL:
		await get_tree().physics_frame
		frames[0] += 1
		frames[1] += 1 if _feet.is_stepping(0) or _feet.is_stepping(1) else 0

	return frames


func _measure() -> void:
	var skeleton: Skeleton3D = _model.skeleton()
	var hips: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(&"pelvis")).origin

	for side in 2:
		var ball: int = skeleton.find_bone(Footwork.LEGS[side][3])

		_ahead[side] = skeleton.get_bone_global_pose(ball).origin.z - hips.z
