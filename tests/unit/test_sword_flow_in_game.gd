extends GutTest
## The cuts of the sword (SwordFlow) as he gives them in the game, with one hand and with both on
## the hilt, and the blows of two weapons of a kind (TwinFlow), by the pace of the presses: one
## after the other, each after the end of the one before, and each from rest. He stands on the
## ground, a foot that stands stays, and the hips go from one cut into the next as hips do.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOTH_HANDS: WeaponPoses.Hold = WeaponPoses.Hold.TWO_HAND
## Presses this many frames apart, as who mashes the button, who waits for the end of each cut and
## who gives one from rest at a time; and what a foot that stands may slide in one frame (m).
const PRESS_FRAMES: Array[int] = [10, 50, 130]
const COMBO_FRAMES: int = 330
const MAX_SLIP: float = 0.03
const MAX_LOWER_FOOT: float = 0.1
## Between two cuts, for a couple of frames, the pose is a mix of both and a toe dips this much (m).
const MAX_BURIED: float = 0.06
## Two weapons of each kind, in the right hand and in the left one.
const PAIRS: Array[Array] = [
	[&"espada_curta", &"espada_longa"],
	[&"adaga", &"adaga"],
	[&"lanca", &"lanca"],
	[&"machado", &"maca"],
	[&"clava", &"clava"],
]
const PAIR_PRESS_FRAMES: Array[int] = [10, 50]
## The last blow of two axes comes down from a leap: in this part of it (s), from the frame he takes
## off in, no foot stands on the ground.
const LEAP: FighterMoves.Move = FighterMoves.Move.TWIN_QUAKE
const IN_THE_AIR: Vector2 = Vector2(11.5, 18.0) / 30.0
## The hips go no faster than this in the body (m/s), read over this long (s) at least.
const HIPS_SPEED: float = 5.2
const READING: float = 1.0 / 60.0
## A frame that took longer than this (s), and the one after it, are no reading: the clip and the
## step of the blow run on two clocks, and there they part.
const LATE: float = 1.25 / 60.0

var _lower_foot: Array[float] = []
var _slips: Array[float] = []
var _last_toes: Array[Vector3] = [Vector3.INF, Vector3.INF]
## How fast the hips went, where they were in the reading before and how long ago that was.
var _hips_speeds: Array[float] = []
var _last_hips: Vector3 = Vector3.INF
var _since: float = 0.0
## The clip of the reading before and how far into it he was (s).
var _last_clip: StringName
var _last_seconds: float = 0.0
var _read_tick: int = 0
var _last_delta: float = 0.0
var _is_late: bool = false
var _steps_before: int
var _last_frame: int = 0


## A slow machine plays the game slower and skips none of it: a frame that caught up with several
## steps of the blow at once read as hips twice as fast.
func before_all() -> void:
	_steps_before = Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1


func after_all() -> void:
	Engine.max_physics_steps_per_frame = _steps_before


func before_each() -> void:
	_lower_foot.clear()
	_slips.clear()
	_last_toes = [Vector3.INF, Vector3.INF]
	_hips_speeds.clear()
	_last_hips = Vector3.INF


# With the first cut of a combo out of the guard, or out of the end of the one before it, always on
# the same clip, a foot jumped 28 cm along the ground and the hips went 6 m/s.
func test_in_the_game_he_cuts_standing_on_the_ground(
	play: Array = use_parameters(_plays())
) -> void:
	var hold: WeaponPoses.Hold = play[0]
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = player.get_node(^"WeaponHands")

	await wait_physics_frames(10)

	if hold == BOTH_HANDS:
		(player.get_node(^"Inventory") as Inventory).unequip(&"broquel")

	hands.set_armed(true)

	if hold == BOTH_HANDS:
		hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_eq(hands.is_two_handed(), hold == BOTH_HANDS)
	await _strike_every(play[1], UnarmedFighter.Attack.SLASH, player)
	_assert_he_stood()


func test_in_the_game_he_strikes_with_two_weapons_standing_on_the_ground(
	play: Array = use_parameters(_plays_of_pairs())
) -> void:
	var player: PlayerController = _spawn_player()
	var inventory: Inventory = player.get_node(^"Inventory")
	var hands: WeaponHands = player.get_node(^"WeaponHands")

	await wait_physics_frames(10)

	for item: StringName in play[0]:
		inventory.add_item(item, 1)

	inventory.equip(play[0][0])
	inventory.equip(play[0][1], ItemCatalog.Slot.OFF_HAND)
	hands.set_armed(true)
	assert_eq(hands.hold(), WeaponPoses.Hold.DUAL)
	await _strike_every(play[1], UnarmedFighter.Attack.TWIN, player)
	_assert_he_stood()


## Presses the button of that attack every so many frames, for the whole of COMBO_FRAMES.
func _strike_every(frames: int, attack: UnarmedFighter.Attack, player: PlayerController) -> void:
	var fighter: UnarmedFighter = player.get_node(^"UnarmedFighter")
	var model: CharacterModel = player.get_node(^"CharacterModel")

	await wait_physics_frames(40)
	model.skeleton().skeleton_updated.connect(_measure_feet.bind(model, fighter))

	for frame in COMBO_FRAMES:
		if frame % frames == 0:
			fighter.request_attack(attack)

		await wait_physics_frames(1)


func _assert_he_stood() -> void:
	assert_gt(_lower_foot.size(), 60, "frames of the cuts were measured")
	assert_lt(_lower_foot.max(), MAX_LOWER_FOOT, "metres of the lower foot, at its highest")
	assert_gt(_lower_foot.min(), -MAX_BURIED, "metres of the lower foot, at its lowest")
	assert_lt(_middle(_lower_foot), 0.02, "metres of the lower foot, half of the time")
	assert_lt(_slips.max(), MAX_SLIP, "metres a standing foot slid in a frame")
	assert_gt(_hips_speeds.size(), 20, "readings of the hips")
	assert_lt(_hips_speeds.max(), HIPS_SPEED, "m/s of the hips")


func _measure_feet(model: CharacterModel, fighter: UnarmedFighter) -> void:
	var skeleton: Skeleton3D = model.skeleton()
	var feet: Footwork = HeroFeet.of(model)
	var heights: Array[float] = []

	var is_up: bool = (
		fighter.current_move() == LEAP
		and fighter.move_seconds() >= IN_THE_AIR.x
		and fighter.move_seconds() < IN_THE_AIR.y
	)

	if not fighter.is_attacking() or not FlowClips.has(model.current_animation()):
		_last_toes = [Vector3.INF, Vector3.INF]
		_last_hips = Vector3.INF

		return

	_measure_hips(model)

	for side in 2:
		var bone: int = skeleton.find_bone(Footwork.LEGS[side][3])
		var toes: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		var height: float = toes.y - 0.015
		var is_standing: bool = height < 0.012 and not feet.is_stepping(side) and not is_up

		heights.append(height)
		toes.y = 0.0

		if is_standing and _last_toes[side].is_finite():
			_slips.append(toes.distance_to(_last_toes[side]))

		_last_toes[side] = toes if is_standing else Vector3.INF

	if not is_up:
		_lower_foot.append(heights.min())


## The pose goes on once in each frame, and the blow that lands asks for it again.
func _measure_hips(model: CharacterModel) -> void:
	var skeleton: Skeleton3D = model.skeleton()
	var bone: int = skeleton.find_bone(Footwork.HIPS[0])
	var hips: Vector3 = model.to_local(
		skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
	)

	if Engine.get_process_frames() != _last_frame:
		_since += get_process_delta_time()
		_is_late = _is_late or maxf(get_process_delta_time(), _last_delta) > LATE
		_last_delta = get_process_delta_time()
		_last_frame = Engine.get_process_frames()

	if _last_hips.is_finite() and _since < READING:
		return

	if _last_hips.is_finite() and not _is_late:
		var steps: int = Engine.get_physics_frames() - _read_tick

		_since = maxf(_since, float(steps) / Engine.physics_ticks_per_second)
		_since = maxf(_since, _gone_on(model))
		_hips_speeds.append(hips.distance_to(_last_hips) / _since)

	_gone_on(model)
	_last_hips = hips
	_since = 0.0
	_read_tick = Engine.get_physics_frames()
	_is_late = false


## How long the clip went on since the last time this was asked (s): put back on the clock of the
## blow, it goes further than the frames in between took.
func _gone_on(model: CharacterModel) -> float:
	var player: AnimationPlayer = model.get_node(^"AnimationPlayer")
	var was_at: float = _last_seconds if player.current_animation == _last_clip else INF

	_last_clip = player.current_animation
	_last_seconds = player.current_animation_position

	return (_last_seconds - was_at) / maxf(player.get_playing_speed(), 0.01)


func _middle(values: Array[float]) -> float:
	var sorted: Array[float] = values.duplicate()

	sorted.sort()

	return sorted[sorted.size() / 2]


## Each hold with each pace of the presses.
func _plays() -> Array:
	var plays: Array = []

	for hold: WeaponPoses.Hold in [WeaponPoses.Hold.SHIELD, BOTH_HANDS]:
		for frames in PRESS_FRAMES:
			plays.append([hold, frames])

	return plays


func _plays_of_pairs() -> Array:
	var plays: Array = []

	for pair in PAIRS:
		for frames in PAIR_PRESS_FRAMES:
			plays.append([pair, frames])

	return plays


func _press(action: StringName) -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true

	return press


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	# A final sample can still be inside Skeleton3D.skeleton_updated at teardown.
	add_child_autoqfree(player)

	return player
