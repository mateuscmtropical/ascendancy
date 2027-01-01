extends GutTest
## The hero on his feet with a weapon in each hand (TwinPoses, tools_src/dual_steps.py): both arms
## low, the blades far from his face, his legs and the ground, in the same step as with one sword.
## With the buckler's steps both blades stood up beside his head (the owner's film of 2027-01-01).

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
	&"ual1/Walk": &"melee/Walk_Armed_Free",
	&"ual1/Jog_Fwd": &"moves/Run_Armed_Free",
	&"ual1/Sprint": &"moves/Sprint_Armed_Free",
}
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
	assert_eq(_model.current_animation(), &"twin/Run_Dual", "and go back to trailing")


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
