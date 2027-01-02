extends GutTest
## The hero with a great sword (GreatPoses and GreatFlow, tools_src/great_steps.py and
## great_flow.py), after the video the owner sent (2027-01-02): its weight is always behind him,
## standing, walking, running and between two blows; each blow goes on with the swing of the one
## before it and nothing stops the blade; and it goes through neither him nor the ground. Before, he
## ran and struck with it as with a short sword.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
const Hold = WeaponPoses.Hold
const AttackWindows = preload("res://features/combat/attack_windows.gd")
# gdlint: enable=constant-name
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const ITEM: StringName = &"oathbreaker"
const WEAPON: String = "espada_renegada"
const OFF: ItemCatalog.Slot = ItemCatalog.Slot.OFF_HAND
## Metres from the grip to the point.
const BLADE: float = 1.415
const FISTS: Array[StringName] = [WeaponHands.MAIN_BONE, WeaponHands.OFF_BONE]
const BALLS: Array[StringName] = [&"ball_l", &"ball_r"]
const STEPS: Array[StringName] = [&"ual1/Walk", &"ual1/Jog_Fwd", &"ual1/Sprint"]
const SAMPLE_SECONDS: float = 1.0 / 30.0
const JOINT_METRES: float = 0.04
const SPINE_DEGREES: float = 3.0
## How far (m) a blade may graze him, and the point be over the ground: the slam lays it there.
const GRAZE: float = -0.02
const LEAST_POINT_HEIGHT: float = 0.0
## Degrees more, or less, that the blade turns in a 60th of a second than in the one before it: it
## was 26, and the blade stood still for a frame in the middle of a cut.
const JOLT: float = 12.0
## Metres between the two fists on the hilt.
const HILT: float = 0.33
const GROUND: float = 0.015
const ACTIONS: Array[StringName] = [&"move_forward", &"walk", &"sprint", &"attack_kick"]
## Seconds the left hand takes to the hilt from the guard, and back home from it.
const LOOSE: float = 0.22
## How far up the blade may point (height of its direction) in the turn all the way round.
const LEVEL: float = 0.6

var _poser: MeleePoser
var _player: PlayerController
var _hands: WeaponHands
var _model: CharacterModel


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func test_every_clip_is_in_the_library() -> void:
	for clip: StringName in GreatFlow.every_clip() + GreatPoses.every_clip():
		assert_true(_poser.has_clip(clip), clip)


func test_the_times_are_the_ones_of_the_blows() -> void:
	for blow: Array in _blows():
		var length: float = MoveTimes.LENGTH_SECONDS_BY_MOVE[blow[1]]

		assert_almost_eq(_poser.length_of(blow[0]), length, 0.01, blow[0])


func test_each_blow_goes_on_with_the_swing_of_the_one_before() -> void:
	var clips: Dictionary[FighterMoves.Move, StringName] = _clips()
	var chain: Array = FighterMoves.GREAT_CHAIN_BY_MOVESET[FighterMoves.Moveset.CUT]
	var next: Array = chain.slice(1).map(func(move: Move) -> StringName: return clips[move])
	var recovery: float = AttackWindows.new().combo_recovery_seconds

	next.append(GreatFlow.linked(clips[chain[0]]))
	_assert_joined(GreatPoses.GUARD_CLIPS[&"combat/Fight_Idle"], 0.0, clips[chain[0]])

	for index in chain.size():
		var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[chain[index]]

		_assert_joined(clips[chain[index]], strike + recovery, next[index])


func test_a_blow_asked_late_starts_in_the_guard() -> void:
	for blow in GreatFlow.NEXT_BLOWS:
		var clip: StringName = GreatFlow.anew(StringName(GreatFlow.PREFIX + blow))

		assert_ne(clip, StringName(GreatFlow.PREFIX + blow))
		_assert_joined(&"great_steps/Guard", 0.0, clip)


func test_every_blow_comes_home_to_the_guard() -> void:
	var last: StringName = _clips()[Move.GREAT_CHOP_HIGH]
	var finish: Array = GreatFlow.finish_of(last)

	for clip: StringName in _blows().map(func(blow: Array) -> StringName: return blow[0]):
		_assert_joined(clip, _poser.length_of(clip), &"great_steps/Guard")

	_assert_joined(last, finish[0], finish[1])
	_assert_joined(finish[1], _poser.length_of(finish[1]), &"great_steps/Guard")


func test_nothing_stops_the_blade_in_the_middle_of_a_swing() -> void:
	for blow: Array in _blows():
		var before: Vector3
		var turned: float = -1.0
		var worst: float = 0.0

		for seconds in _poser.moments_of(blow[0]):
			var blade: Vector3

			_poser.pose(blow[0], seconds)
			blade = _poser.blade_direction()

			if before != Vector3.ZERO:
				var turn: float = rad_to_deg(before.angle_to(blade))

				worst = maxf(worst, absf(turn - turned) if turned >= 0.0 else 0.0)
				turned = turn

			before = blade

		assert_lt(worst, JOLT, "%s: degrees from a frame to the next" % blow[0])


## Coming from the rising cut it was thrown straight up before it went round.
func test_the_turn_all_the_way_round_is_level() -> void:
	var spin: StringName = &"great_flow/Great_Horizontal"
	var highest: float = 0.0

	for seconds in _moments(MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.GREAT_HORIZONTAL]):
		_poser.pose(spin, seconds)
		highest = maxf(highest, _poser.blade_direction().y)

	assert_lt(highest, LEVEL)


func test_both_hands_stay_on_the_hilt() -> void:
	for clip: StringName in GreatFlow.every_clip():
		var comes: float = LOOSE if _starts_in_the_guard(clip) else 0.0

		for seconds in _moments(_poser.length_of(clip) - LOOSE):
			if seconds < comes:
				continue

			_poser.pose(clip, seconds)

			if _poser.bone_origin(FISTS[0]).distance_to(_poser.bone_origin(FISTS[1])) > HILT:
				fail_test("%s at %.2f s" % [clip, seconds])

				return

	pass_test("on the hilt in every one")


func test_the_blade_touches_neither_him_nor_the_ground() -> void:
	var clips: Array = GreatFlow.every_clip() + GreatPoses.every_clip()

	for clip: StringName in clips:
		var nearest: float = INF
		var lowest: float = INF

		for seconds in _moments(_poser.length_of(clip)):
			_poser.pose(clip, seconds)
			lowest = minf(lowest, _poser.blade_point(BLADE).y)

			for part: Array in MeleePoser.PARTS.slice(0, -1):
				nearest = minf(nearest, _poser.blade_from(part, BLADE))

		assert_gt(nearest, GRAZE, "%s: metres from him" % clip)
		assert_gt(lowest, LEAST_POINT_HEIGHT, "%s: metres from the ground" % clip)


## On the move its weight is behind him, and never up before his face.
func test_the_blade_is_behind_him_standing_and_on_the_move() -> void:
	for hold: Hold in GreatPoses.HOLDS:
		for stance: StringName in STEPS + [&"ual1/Idle", &"combat/Jump_Air"] as Array[StringName]:
			for faces_foe: bool in [false, true]:
				var clip: StringName = GreatPoses.stance_clip(hold, stance, stance, faces_foe)

				for seconds in _moments(_poser.length_of(clip)):
					_poser.pose(clip, seconds)

					if _poser.blade_point(BLADE).z > _poser.bone_origin(&"Head").z:
						fail_test("%s at %.2f s" % [clip, seconds])

						return

	pass_test("behind him in every one")


func test_the_table_has_the_feet_each_clip_lifts() -> void:
	for blow: Array in _blows():
		var lifted: Array = []

		for side: int in 2:
			var highest: float = 0.0

			for seconds in _moments(MoveTimes.STRIKE_SECONDS_BY_MOVE[blow[1]] + SAMPLE_SECONDS):
				_poser.pose(blow[0], seconds)
				highest = maxf(highest, _poser.bone_origin(Footwork.LEGS[side][3]).y - GROUND)

			if highest > 0.03:
				lifted.append(side)

		assert_eq(lifted, GreatFlow.steps_of(blow[0]), blow[0])


func test_a_great_sword_goes_to_both_hands_by_itself() -> void:
	await _armed_with(ITEM)
	assert_eq(_hands.hold(), Hold.TWO_HAND)
	assert_eq(_hands.clip_for(&"combat/Fight_Idle"), &"great_steps/Guard")
	assert_eq(_hands.clip_for(&"ual1/Jog_Fwd"), &"great_steps/Run")
	assert_eq(_hands.hit_clip(), GreatPoses.HIT)
	assert_eq(MoveShift._suffix(_hands), "_Great")
	assert_eq(_dodge()._roll_animation(), GreatPoses.DASH)

	_hands.face_foe(true)
	assert_eq(_hands.clip_for(&"ual1/Jog_Fwd"), &"great_steps/Run_Facing")


func test_one_hand_is_still_his_to_choose() -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = &"attack_kick"
	press.pressed = true

	await _armed_with(ITEM)
	_hands.take_input(press, true)
	assert_eq(_hands.hold(), Hold.FREE)
	assert_eq(_hands.clip_for(&"ual1/Idle"), &"great_steps/Rest", "on his shoulder all the same")
	assert_eq(_hands.hit_clip(), WeaponPoses.HIT_BY_HOLD[Hold.FREE])

	_hands.take_input(press, true)
	assert_eq(_hands.hold(), Hold.TWO_HAND)


func test_with_a_shield_he_holds_it_in_one_hand() -> void:
	await _armed_with(ITEM, &"broquel")
	assert_eq(_hands.hold(), Hold.SHIELD)
	assert_eq(_hands.clip_for(&"ual1/Jog_Fwd"), &"melee/Run_Armed")


func test_another_sword_stays_in_one_hand() -> void:
	await _armed_with(&"espada_longa")
	assert_eq(_hands.hold(), Hold.FREE)
	assert_eq(_hands.clip_for(&"ual1/Jog_Fwd"), &"melee/Run_Armed_Free")


func test_the_clip_goes_by_where_the_blow_finds_him() -> void:
	var great: StringName = &"great_flow/Great_Rising"

	assert_eq(FlowClips.at(great, FlowClips.Entry.SWING), great)
	assert_eq(FlowClips.at(great, FlowClips.Entry.GUARD), &"great_flow/Great_Rising_Anew")
	assert_eq(
		FlowClips.at(&"great_flow/Great_Diagonal", FlowClips.Entry.COMBO_END),
		&"great_flow/Great_Diagonal_On"
	)
	assert_true(FlowClips.turns_by_itself(&"great_flow/Great_Horizontal_Anew"))
	assert_false(FlowClips.turns_by_itself(great))


func test_the_game_paces_his_walk_by_its_own_steps() -> void:
	var player: AnimationPlayer
	var speed: float

	await _armed_with(ITEM)
	Input.action_press(&"walk")
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	player = _model.get_node(^"AnimationPlayer")
	speed = Vector2(_player.velocity.x, _player.velocity.z).length()

	assert_eq(_model.current_animation(), &"great_steps/Walk")
	assert_almost_eq(
		player.speed_scale * GreatPoses.WALK_GROUND / _poser.length_of(&"great_steps/Walk"),
		speed,
		0.05
	)


## The body shown is that of the clip: the sprint was the one with empty hands, the sword swinging
## up ahead of him with the arm.
func test_he_sprints_with_it_behind_him() -> void:
	var skeleton: Skeleton3D
	var furthest: float = -INF

	await _armed_with(ITEM)
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await wait_physics_frames(50)
	skeleton = _model.skeleton()
	assert_eq(_model.current_animation(), &"great_steps/Sprint")

	for frame in 40:
		var hand: Basis

		await wait_physics_frames(1)
		hand = skeleton.get_bone_global_pose(skeleton.find_bone(WeaponHands.MAIN_BONE)).basis
		furthest = maxf(
			furthest, (hand.orthonormalized() * WeaponHands.MAIN_GRIP_BASIS * Vector3.UP).z
		)

	assert_lt(furthest, 0.0, "the blade points behind him all the way")


func _clips() -> Dictionary[FighterMoves.Move, StringName]:
	return GreatFlow.move_clips(Hold.TWO_HAND, WEAPON)


## Every blow, out of the guard, of the one before it and of another combo: its clip and its move.
func _blows() -> Array:
	var blows: Array = []
	var clips: Dictionary[FighterMoves.Move, StringName] = _clips()

	for move in clips:
		for clip: StringName in [
			clips[move], GreatFlow.linked(clips[move]), GreatFlow.anew(clips[move])
		]:
			if not blows.has([clip, move]):
				blows.append([clip, move])

	return blows


func _starts_in_the_guard(clip: StringName) -> bool:
	_poser.pose(clip, 0.0)

	return _poser.bone_origin(FISTS[0]).distance_to(_poser.bone_origin(FISTS[1])) > HILT


## The pose of one clip at that second is the one the other starts in.
func _assert_joined(one: StringName, seconds: float, other: StringName) -> void:
	var marks: Array
	var starts: Array

	_poser.pose(one, seconds)
	marks = _marks()
	_poser.pose(other, 0.0)
	starts = _marks()

	assert_lt(rad_to_deg(marks[0].angle_to(starts[0])), SPINE_DEGREES, "%s, %s" % [one, other])

	for index: int in range(1, marks.size()):
		assert_lt(
			marks[index].distance_to(starts[index]),
			JOINT_METRES,
			"%s, %s: %d" % [one, other, index]
		)


## The turn of the chest, and where both hands, the hips and the point of the blade are.
func _marks() -> Array:
	return [
		_poser.bone_basis(&"spine_03").get_rotation_quaternion(),
		_poser.bone_origin(FISTS[0]),
		_poser.bone_origin(FISTS[1]),
		_poser.bone_origin(&"pelvis"),
	]


func _moments(last: float) -> Array:
	return range(floori(last / SAMPLE_SECONDS) + 1).map(
		func(index: int) -> float: return index * SAMPLE_SECONDS
	)


func _dodge() -> PlayerDodge:
	return (_player.get_node(^"PlayerCombat") as PlayerCombat).dodge


func _armed_with(right: StringName, left: StringName = &"") -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var inventory: Inventory

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_hands = _player.get_node(^"WeaponHands")
	_model = _player.get_node(^"CharacterModel")
	inventory = _player.get_node(^"Inventory")

	for slot: ItemCatalog.Slot in [ItemCatalog.Slot.MAIN_HAND, OFF]:
		if inventory.equipped_in(slot) != &"":
			inventory.unequip(inventory.equipped_in(slot))

	inventory.add_item(right, 1)
	inventory.equip(right)

	if left != &"":
		inventory.add_item(left, 1)
		inventory.equip(left, OFF)

	await wait_physics_frames(2)
	_hands.set_armed(true)
	await wait_physics_frames(2)
