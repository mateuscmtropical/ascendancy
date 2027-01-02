extends GutTest
## The hero on his feet with a weapon in each hand (TwinPoses, tools_src/dual_steps.py): both arms
## low, the blades ahead of him and far from his face, his legs and the ground, in the same step as
## with one sword. With the buckler's steps both blades stood up beside his head (the owner's film
## of 2027-01-01); with the trunk of the old run he flailed, seen from the front.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const OFF: ItemCatalog.Slot = ItemCatalog.Slot.OFF_HAND
const FISTS: Array[StringName] = [WeaponHands.MAIN_BONE, WeaponHands.OFF_BONE]
const SHOULDERS: Dictionary[StringName, StringName] = {
	WeaponHands.MAIN_BONE: &"upperarm_r", WeaponHands.OFF_BONE: &"upperarm_l"
}
const STANDING: Array[StringName] = [&"combat/Fight_Idle", &"ual1/Idle"]
const STEPS: Array[StringName] = [&"ual1/Walk", &"ual1/Jog_Fwd", &"ual1/Sprint"]
## Metres from the grip to the point: a dagger, a short sword and a long one; and a spear.
const BLADES: Array[float] = [0.34, 0.72, 0.97]
const SPEAR: float = 1.28
## Metres a point keeps under the neck, and a fist under the shoulder.
const UNDER_THE_NECK: float = 0.3
const UNDER_THE_SHOULDER: float = 0.2
const OVER_THE_FLOOR: float = 0.02
## The step of one sword whose legs these have, by the one asked.
const LEGS: Dictionary[StringName, StringName] = {
	&"ual1/Jog_Fwd": &"moves/Run_Armed_Free",
	&"ual1/Sprint": &"moves/Sprint_Armed_Free",
}
const FOREARMS: Dictionary[StringName, StringName] = {
	WeaponHands.MAIN_BONE: &"lowerarm_r", WeaponHands.OFF_BONE: &"lowerarm_l"
}
const BALLS: Array[StringName] = [&"ball_l", &"ball_r"]
## The most (degrees) a hand bends from its forearm, and the chest turns from one side to the other
## in a stride. It was 65 and 120.
const WRIST: float = 50.0
const TURN: float = 40.0
## Metres a hand hangs out of its own shoulder at most: further, and his arms are wings.
const SPREAD: float = 0.3
## Metres between the feet of a man who walks, and how much the one that stands may rise.
const APART: float = 0.16
const FLAT: float = 0.002
const ACTIONS: Array[StringName] = [&"move_forward", &"sprint", &"walk"]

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


func test_no_blade_rises_to_his_face_standing_or_on_the_move() -> void:
	for clip in _clips():
		for moment in _poser.moments_of(clip):
			_poser.pose(clip, moment)

			var neck: float = _poser.bone_origin(&"neck_01").y

			for fist in FISTS:
				var shoulder: float = _poser.bone_origin(SHOULDERS[fist]).y

				_poser.hand = fist

				if (
					_poser.blade_point(BLADES[-1]).y > neck - UNDER_THE_NECK
					or _poser.bone_origin(fist).y > shoulder - UNDER_THE_SHOULDER
				):
					fail_test("%s at %.2f s, %s" % [clip, moment, fist])

					return

	pass_test("low in every one")


func test_no_blade_touches_him_or_the_ground() -> void:
	for clip in _clips():
		for length: float in [SPEAR] if clip.ends_with(TwinPoses.SPEARS) else BLADES:
			assert_gt(_clearance(clip, length), 0.0, "%s, %.2f m" % [clip, length])


func test_his_legs_are_those_of_the_step_with_one_sword() -> void:
	for stance in LEGS:
		for clip: StringName in _clips_of(stance):
			assert_almost_eq(_poser.length_of(clip), _poser.length_of(LEGS[stance]), 0.001, clip)

			for share in 8:
				var moment: float = _poser.length_of(clip) * share / 8.0
				var feet: Array = _feet_at(clip, moment)
				var theirs: Array = _feet_at(LEGS[stance], moment)

				assert_almost_eq(feet[0], theirs[0], Vector3.ONE * 0.01, "%s, left" % clip)
				assert_almost_eq(feet[1], theirs[1], Vector3.ONE * 0.01, "%s, right" % clip)


func test_a_spear_in_either_hand_goes_level_at_his_side() -> void:
	await _armed_with(&"lanca", &"lanca")
	assert_eq(_hands.clip_for(&"ual1/Jog_Fwd"), &"twin/Run_Dual_Spears")
	assert_eq(MoveShift._suffix(_hands), "_Dual_Spears")

	await _armed_with(&"adaga", &"lanca")
	assert_eq(_hands.clip_for(&"ual1/Idle"), &"twin/Rest_Spears")

	await _armed_with(&"adaga", &"adaga")
	assert_eq(_hands.clip_for(&"ual1/Jog_Fwd"), &"twin/Run_Dual")
	assert_eq(MoveShift._suffix(_hands), "_Dual")


func test_he_walks_on_two_feet_a_hand_apart_in_step_with_the_others() -> void:
	for clip: StringName in _clips_of(&"ual1/Walk"):
		var left: Array[Vector3] = _path_of(&"ball_l", clip)
		var right: Array[Vector3] = _path_of(&"ball_r", clip)
		var furthest: int = 0

		assert_almost_eq(_poser.length_of(clip), _poser.length_of(&"melee/Walk_Armed"), 0.001, clip)

		for index in left.size():
			if left[index].x - right[index].x < APART:
				fail_test("%s: %.2f m apart" % [clip, left[index].x - right[index].x])

				return

			if left[index].z > left[furthest].z:
				furthest = index

		assert_almost_eq(
			furthest / (left.size() - 1.0),
			StrideTree.PHASES[StrideTree.Point.WALK],
			0.05,
			"%s: the left foot is as far ahead as it goes" % clip
		)


## The steps are longer than with one sword: the game has to know it, or the feet slide.
func test_the_foot_on_the_ground_goes_back_as_fast_as_he_walks() -> void:
	for clip: StringName in _clips_of(&"ual1/Walk"):
		var pace: float = StrideTree.ground_of(StrideTree.Point.WALK, clip) / _poser.length_of(clip)

		for ball in BALLS:
			var path: Array[Vector3] = _path_of(ball, clip)
			var floor_at: float = path.reduce(_lower).y + FLAT
			var standing: int = 0
			var worst: float = 0.0

			for index in range(1, path.size()):
				if maxf(path[index - 1].y, path[index].y) > floor_at:
					continue

				var speed: float = (path[index - 1].z - path[index].z) / MeleePoser.SAMPLE_SECONDS

				worst = maxf(worst, absf(speed - pace))
				standing += 1

			assert_gt(standing, 0.4 * path.size(), "%s: %s stands" % [clip, ball])
			assert_lt(worst, 0.05 * pace, "%s: %s does not slide" % [clip, ball])


func test_the_game_paces_the_walk_of_two_weapons_by_its_own_steps() -> void:
	var player: AnimationPlayer
	var speed: float

	await _armed_with(&"espada_curta", &"espada_curta")
	Input.action_press(&"walk")
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	player = _model.get_node(^"AnimationPlayer")
	speed = Vector2(_player.velocity.x, _player.velocity.z).length()

	assert_eq(_model.current_animation(), &"twin/Walk_Dual")
	assert_almost_eq(
		player.speed_scale * TwinPoses.WALK_GROUND / _poser.length_of(&"twin/Walk_Dual"),
		speed,
		0.05
	)


func test_his_chest_hardly_turns_from_side_to_side() -> void:
	for stance in STEPS:
		for clip: StringName in _clips_of(stance):
			var least: float = INF
			var most: float = -INF

			for moment in _poser.moments_of(clip):
				_poser.pose(clip, moment)

				var across: Vector3 = (
					_poser.bone_origin(&"upperarm_l") - _poser.bone_origin(&"upperarm_r")
				)
				var turned: float = rad_to_deg(atan2(-across.z, across.x))

				least = minf(least, turned)
				most = maxf(most, turned)

			assert_lt(most - least, TURN, "%s: degrees from one side to the other" % clip)


func test_his_arms_hang_from_his_shoulders_and_are_not_spread() -> void:
	for clip in _clips():
		for moment in _poser.moments_of(clip):
			_poser.pose(clip, moment)

			for fist in FISTS:
				var out: Vector3 = _poser.bone_origin(fist) - _poser.bone_origin(SHOULDERS[fist])

				if absf(out.x) > SPREAD:
					fail_test("%s at %.2f s, %s: %.2f m" % [clip, moment, fist, out.x])

					return

	pass_test("near him in every one")


func test_both_blades_go_ahead_of_him_in_line_with_their_arms() -> void:
	for clip in _clips():
		for moment in _poser.moments_of(clip):
			_poser.pose(clip, moment)

			for fist in FISTS:
				_poser.hand = fist

				var blade: Vector3 = _poser.blade_direction()
				var forearm: Vector3 = _poser.bone_origin(fist) - _poser.bone_origin(FOREARMS[fist])
				var bend: float = rad_to_deg(forearm.angle_to(_poser.bone_basis(fist).y))

				if blade.z < 0.35 or blade.y > 0.2 or bend > WRIST:
					fail_test("%s at %.2f s, %s: %s, %.0f" % [clip, moment, fist, blade, bend])

					return

	pass_test("ahead in every one")


## The enemy is locked in the middle of a step: nobody asks for another one, and the foot that was
## ahead goes on ahead.
func test_round_a_locked_enemy_both_points_stay_at_him() -> void:
	var before: float

	await _armed_with(&"espada_curta", &"espada_curta")
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)
	assert_eq(_model.current_animation(), &"twin/Run_Dual")

	before = _model.animation_phase()
	_hands.face_foe(true)
	assert_eq(_model.current_animation(), &"twin/Run_Dual_Facing")
	assert_almost_eq(_model.animation_phase(), before, 0.05)

	_player.lock_facing = Vector3.FORWARD
	await wait_physics_frames(5)
	assert_eq(_model.current_animation(), &"twin/Run_Dual_Facing")

	_player.lock_facing = Vector3.ZERO
	await wait_physics_frames(2)
	assert_eq(_model.current_animation(), &"twin/Run_Dual", "and go back to his own way")


func test_he_rolls_with_both_blades_behind_him() -> void:
	var dodge: PlayerDodge

	await _armed_with(&"espada_curta", &"espada_curta")
	dodge = (_player.get_node(^"PlayerCombat") as PlayerCombat).dodge
	assert_eq(dodge._roll_animation(), &"dash/Dash_Dual")

	await _armed_with(&"lanca", &"lanca")
	assert_eq(dodge._roll_animation(), &"dash/Dash_Dual_Spears")


## What he shows standing and in each step, round an enemy and with spears too.
func _clips() -> Array[StringName]:
	var clips: Array[StringName] = []

	for stance: StringName in STANDING + STEPS:
		clips.append_array(_clips_of(stance))

	return clips


func _clips_of(stance: StringName) -> Array[StringName]:
	var clips: Array[StringName] = []

	for weapons: String in ["", TwinPoses.SPEARS]:
		for faces_foe: bool in [false, true]:
			var clip: StringName = TwinPoses.stance_clip(stance, weapons, faces_foe)

			if not clips.has(clip):
				clips.append(clip)

	return clips


## The nearest (m) either blade gets to his body, and its point to the ground.
func _clearance(clip: StringName, length: float) -> float:
	var nearest: float = INF

	for index in _poser.moments_of(clip).size():
		if index % 3 != 0:
			continue

		_poser.pose(clip, index * MeleePoser.SAMPLE_SECONDS)

		for fist in FISTS:
			_poser.hand = fist
			nearest = minf(nearest, _poser.blade_point(length).y - OVER_THE_FLOOR)

			for part: Array in MeleePoser.PARTS.slice(0, -1):
				nearest = minf(nearest, _poser.blade_from(part, length))

	return nearest


func _path_of(bone: StringName, clip: StringName) -> Array[Vector3]:
	var path: Array[Vector3] = []

	for moment in _poser.moments_of(clip):
		_poser.pose(clip, moment)
		path.append(_poser.bone_origin(bone))

	return path


func _lower(one: Vector3, other: Vector3) -> Vector3:
	return one if one.y < other.y else other


func _feet_at(clip: StringName, moment: float) -> Array:
	_poser.pose(clip, moment)

	return [_poser.bone_origin(&"foot_l"), _poser.bone_origin(&"foot_r")]


func _armed_with(right: StringName, left: StringName) -> void:
	var inventory: Inventory

	if _player == null:
		var ground: StaticBody3D = StaticBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()

		shape.shape = WorldBoundaryShape3D.new()
		ground.add_child(shape)
		add_child_autofree(ground)
		_player = PLAYER_SCENE.instantiate()
		add_child_autofree(_player)
		_hands = _player.get_node(^"WeaponHands")
		_model = _player.get_node(^"CharacterModel")

	inventory = _player.get_node(^"Inventory")
	_hands.set_armed(false)

	for slot: ItemCatalog.Slot in [ItemCatalog.Slot.MAIN_HAND, OFF]:
		if inventory.equipped_in(slot) != &"":
			inventory.unequip(inventory.equipped_in(slot))

	inventory.add_item(right, 1)
	inventory.equip(right)
	inventory.add_item(left, 1)
	inventory.equip(left, OFF)
	await wait_physics_frames(2)
	_hands.set_armed(true)
	await wait_physics_frames(2)
