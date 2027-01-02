extends GutTest
## A pegada escolhe os clipes (WeaponPoses) e é conferida em toda troca: sacar, guardar, pegar ou
## largar o escudo, uma mão ou duas. Reclamações do dono: "ao correr ele está correndo como se
## estivesse segurando o escudo, mesmo desequipado" e "na corrida e anda ele tem que segurar com
## as duas mãos". Os passos de quem leva escudo ficam os mesmos de sempre; os cortes da espada numa
## mão só (os três combos, correndo, saindo da esquiva e segurado) são os de SwordFlow em toda
## pegada.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STANCES: Array[StringName] = [
	&"combat/Fight_Idle", &"ual1/Idle", &"ual1/Walk", &"ual1/Jog_Fwd", &"ual1/Sprint"
]
const SHIELD_CLIPS: Dictionary[StringName, StringName] = {
	&"combat/Fight_Idle": &"melee/Sword_Idle",
	&"ual1/Idle": &"melee/Idle_Armed",
	&"ual1/Walk": &"melee/Walk_Armed",
	&"ual1/Jog_Fwd": &"melee/Run_Armed",
	&"ual1/Sprint": &"melee/Sprint_Armed",
}
const SUFFIX_BY_HOLD: Dictionary[WeaponPoses.Hold, String] = {
	WeaponPoses.Hold.FREE: "_Free",
	WeaponPoses.Hold.TWO_HAND: "_2H",
}
const FREE_CUTS: Dictionary[UnarmedFighter.Move, StringName] = {
	UnarmedFighter.Move.SLASH_DIAGONAL: &"flow/Slash_Diagonal_Free",
	UnarmedFighter.Move.SLASH_HORIZONTAL: &"flow/Slash_Horizontal_Free",
	UnarmedFighter.Move.SLASH_CHOP: &"melee/Chop_Free",
	UnarmedFighter.Move.SLASH_PLUNGE: &"leap_chop/Leap_Free",
	UnarmedFighter.Move.SLASH_HEAVY: &"flow/Heavy_Slash_Free",
	UnarmedFighter.Move.SLASH_SMASH: &"melee/Smash_Free",
	UnarmedFighter.Move.THRUST: &"melee/Thrust_Free",
	UnarmedFighter.Move.THRUST_LONG: &"melee/Thrust_Long_Free",
	UnarmedFighter.Move.SLASH_RUNNING: &"flow/Run_Slash_Free",
	UnarmedFighter.Move.SLASH_RISING: &"flow/Slash_Rising_Free",
	UnarmedFighter.Move.SLASH_CHOP_HIGH: &"flow/Chop_High_Free",
	UnarmedFighter.Move.STAB_QUICK: &"melee/Stab_Quick_Free",
	UnarmedFighter.Move.SLICE: &"melee/Slice_Free",
	UnarmedFighter.Move.SMASH_SIDE: &"melee/Smash_Side_Free",
	UnarmedFighter.Move.THRUST_HEAVY: &"melee/Heavy_Thrust_Free",
	UnarmedFighter.Move.SMASH_HEAVY: &"melee/Heavy_Smash_Free",
	UnarmedFighter.Move.SLASH_ROLL: &"flow/Roll_Slash_Free",
	UnarmedFighter.Move.THRUST_RUNNING: &"melee/Thrust_Long_Free",
	UnarmedFighter.Move.BACKHAND_FALL: &"flow/Backhand_Fall_Free",
	UnarmedFighter.Move.LOW_SWEEP: &"flow/Low_Sweep_Free",
	UnarmedFighter.Move.TURNING_CUT: &"flow/Turning_Cut_Free",
	UnarmedFighter.Move.DRIVING_THRUST: &"flow/Driving_Thrust_Free",
	UnarmedFighter.Move.SNAP_DOWN: &"flow/Snap_Down_Free",
	UnarmedFighter.Move.SNAP_UP: &"flow/Snap_Up_Free",
	UnarmedFighter.Move.ROUND_CUT: &"flow/Round_Cut_Free",
	UnarmedFighter.Move.FALLING_BACKHAND: &"flow/Falling_Backhand_Free",
}


func test_every_clip_a_hold_asks_for_is_in_the_library(
	clip: StringName = use_parameters(WeaponPoses.every_clip())
) -> void:
	var poser: MeleePoser = MeleePoser.new()

	add_child_autofree(poser)

	assert_true(poser.has_clip(clip), "%s não está no melee.glb" % clip)


func test_every_move_clip_is_in_the_library(
	move: UnarmedFighter.Move = use_parameters(UnarmedFighter.SLASH_MOVES.keys())
) -> void:
	var poser: MeleePoser = MeleePoser.new()

	add_child_autofree(poser)

	assert_true(poser.has_clip(UnarmedFighter.ANIMATION_BY_MOVE[move]))


func test_the_shield_hold_keeps_its_clips() -> void:
	assert_eq(WeaponPoses.STANCE_CLIPS_BY_HOLD[WeaponPoses.Hold.SHIELD], SHIELD_CLIPS)
	assert_eq(WeaponPoses.MOVE_CLIPS_BY_HOLD[WeaponPoses.Hold.SHIELD], {})
	assert_eq(WeaponPoses.ROLL_BY_HOLD[WeaponPoses.Hold.SHIELD], &"dash/Dash_Armed")
	assert_eq(WeaponPoses.HIT_BY_HOLD[WeaponPoses.Hold.SHIELD], &"melee/Hit")
	assert_eq(WeaponPoses.DRAW_BY_HOLD[WeaponPoses.Hold.SHIELD], &"melee/Draw")
	assert_eq(WeaponPoses.SHEATHE_BY_HOLD[WeaponPoses.Hold.SHIELD], &"melee/Sheathe")
	assert_eq(WeaponPoses.BLOCK_ANIMATION, &"melee/Blocking")
	assert_eq(
		WeaponPoses.BLOCK_CLIP_BY_ANIMATION,
		{&"ual1/Walk": &"melee/Block_Walk", &"ual1/Jog_Fwd": &"melee/Block_Run"}
	)
	assert_almost_eq(WeaponPoses.DRAW_GRAB_SECONDS, 0.3, 0.001)
	assert_almost_eq(WeaponPoses.SHEATHE_GRAB_SECONDS, 14.0 / 30.0, 0.001)


func test_every_stance_has_its_own_clip_in_the_holds_without_a_shield(
	hold: WeaponPoses.Hold = use_parameters(SUFFIX_BY_HOLD.keys())
) -> void:
	for stance in STANCES:
		var expected: String = String(SHIELD_CLIPS[stance]) + SUFFIX_BY_HOLD[hold]

		assert_eq(String(WeaponPoses.stance_clip(hold, stance)), expected)


func test_with_the_shield_the_body_steps_as_before() -> void:
	var player: PlayerController = await _armed_player(true)
	var hands: WeaponHands = player.get_node("WeaponHands")

	assert_eq(hands.hold(), WeaponPoses.Hold.SHIELD)

	for stance in STANCES:
		assert_eq(hands.animation_for(stance), SHIELD_CLIPS[stance])

	assert_eq(hands.clip_for(&"combat/Jump_Air"), &"combat/Jump_Air")
	assert_eq((player.get_node("UnarmedFighter") as UnarmedFighter).clip_by_move, _shield_cuts())


func test_without_a_shield_the_left_arm_runs_free() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	assert_eq(hands.hold(), WeaponPoses.Hold.FREE)
	assert_eq(hands.animation_for(&"ual1/Jog_Fwd"), &"melee/Run_Armed_Free")
	assert_eq(hands.animation_for(&"ual1/Walk"), &"melee/Walk_Armed_Free")
	assert_eq(hands.animation_for(&"ual1/Idle"), &"melee/Idle_Armed_Free")
	assert_eq(fighter.clip_by_move, FREE_CUTS)
	assert_false(fighter.is_two_handed)


func test_two_hands_hold_the_hilt_standing_stepping_and_in_the_air() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_eq(hands.hold(), WeaponPoses.Hold.TWO_HAND)
	assert_eq(hands.animation_for(&"ual1/Idle"), &"melee/Idle_Armed_2H")
	assert_eq(hands.animation_for(&"ual1/Walk"), &"melee/Walk_Armed_2H")
	assert_eq(hands.animation_for(&"ual1/Jog_Fwd"), &"melee/Run_Armed_2H")
	assert_eq(hands.animation_for(&"ual1/Sprint"), &"melee/Sprint_Armed_2H")
	assert_eq(hands.clip_for(&"combat/Jump_Air"), &"melee/Jump_Air_2H")
	assert_eq(hands.clip_for(&"ual1/Jump_Land"), &"melee/Jump_Land_2H")
	assert_true(fighter.is_two_handed)
	assert_eq(fighter.animation_of(UnarmedFighter.Move.SLASH_PLUNGE), &"leap_chop/Leap_2H")


func test_two_hands_strike_with_the_great_cuts() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	hands.take_input(_press(&"attack_punch"), true)

	assert_eq(fighter.current_move(), UnarmedFighter.Move.GREAT_DIAGONAL)
	assert_eq(fighter.animation_of(fighter.current_move()), &"flow/Great_Diagonal")


func test_the_body_shows_the_new_hold_at_once_when_the_grip_changes() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var model: CharacterModel = player.get_node("CharacterModel")

	await wait_physics_frames(3)

	assert_eq(model.current_animation(), &"melee/Idle_Armed_Free")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_eq(model.current_animation(), &"melee/Idle_Armed_2H")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_eq(model.current_animation(), &"melee/Idle_Armed_Free")


func test_changing_grip_mid_step_keeps_the_stride_and_blends_in() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var model: CharacterModel = player.get_node("CharacterModel")
	var walker: AnimationPlayer = model.get_node("AnimationPlayer")
	var phase_before: float

	model.play_animation(hands.animation_for(&"ual1/Walk"), 1.0, 0.0, 0.4)
	phase_before = model.animation_phase()
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_eq(model.current_animation(), &"melee/Walk_Armed_2H")
	assert_gt(phase_before, 0.2, "the walk was mid-stride")
	assert_almost_eq(model.animation_phase(), phase_before, 0.03, "the feet keep their place")
	assert_almost_eq(
		walker.get_playing_speed(), 1.0, 0.001, "the step plays on while the hand goes to the hilt"
	)
	assert_gt(WeaponHands.HOLD_BLEND_SECONDS, 0.2, "slow enough for the hand to travel, not jump")
	assert_gt(SwitchGesture.BLEND_SECONDS, 0.12, "the reach for the hilt is eased in")


func test_taking_and_dropping_the_shield_changes_the_clips_at_once() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var model: CharacterModel = player.get_node("CharacterModel")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var inventory: Inventory = player.get_node("Inventory")

	await wait_physics_frames(3)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	inventory.equip(&"broquel")

	assert_eq(hands.hold(), WeaponPoses.Hold.SHIELD)
	assert_eq(model.current_animation(), &"melee/Idle_Armed")
	assert_eq(fighter.clip_by_move, _shield_cuts())
	assert_false(fighter.is_two_handed)
	assert_almost_eq(fighter.grip_power, 1.0, 0.001)

	inventory.unequip(&"broquel")

	assert_eq(hands.hold(), WeaponPoses.Hold.FREE)
	assert_eq(model.current_animation(), &"melee/Idle_Armed_Free")
	assert_eq(fighter.clip_by_move, FREE_CUTS)


func test_sheathing_gives_the_fists_their_clips_back() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	hands.set_armed(false)

	assert_eq(fighter.clip_by_move, {})
	assert_false(fighter.is_two_handed)
	assert_eq(hands.animation_for(&"ual1/Jog_Fwd"), &"ual1/Jog_Fwd")
	assert_eq(hands.clip_for(&"combat/Jump_Air"), &"combat/Jump_Air")


func test_stopping_settles_into_the_rest_of_the_hold() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var model: CharacterModel = player.get_node("CharacterModel")

	model.play_animation(hands.animation_for(&"ual1/Walk"))
	hands.rest_on(&"ual1/Idle", 0.1, 0.5)

	assert_eq(model.current_animation(), &"melee/Idle_Armed_Free")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	hands.land_on(&"ual1/Jump_Land", &"ual1/Idle", HeroMotion.TUNING.landing_blend)

	assert_eq(model.current_animation(), &"melee/Idle_Armed_2H", "landing ends in the armed rest")


func test_the_roll_follows_the_hold() -> void:
	var player: PlayerController = await _armed_player(false)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var dodge: PlayerDodge = player.find_children("*", "PlayerDodge", true, false)[0]
	var inventory: Inventory = player.get_node("Inventory")

	assert_eq(dodge._roll_animation(), &"dash/Dash_Armed_Free")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_eq(dodge._roll_animation(), &"dash/Dash_Armed_2H")

	inventory.equip(&"broquel")

	assert_eq(dodge._roll_animation(), &"dash/Dash_Armed")

	hands.set_armed(false)

	assert_eq(dodge._roll_animation(), PlayerDodge.ROLL_ANIMATION)


func test_drawing_without_a_shield_plays_the_free_hand_draw() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var hands: WeaponHands
	var overlay: UpperBodyOverlay

	add_child_autofree(player)
	await wait_physics_frames(2)
	(player.get_node("Inventory") as Inventory).unequip(&"broquel")
	hands = player.get_node("WeaponHands")
	hands.toggle_drawn()
	overlay = player.find_children("*", "UpperBodyOverlay", true, false)[0]

	assert_true(hands.is_switching())
	assert_false(hands.is_armed(), "the sword changes place only at the grab")

	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.1)

	assert_true(hands.is_armed())
	assert_not_null(overlay)


## Com chão: sem ele o corpo cai e, passada a folga (PlayerController.OFF_FLOOR_GRACE_SECONDS),
## mostra o clipe do ar no lugar da postura. Numa suíte longa a folga estoura antes das medidas.
func _armed_player(has_shield: bool) -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(2)

	if not has_shield:
		(player.get_node("Inventory") as Inventory).unequip(&"broquel")

	(player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(1)

	return player


## With the buckler only the three combos of the sword change clips.
func _shield_cuts() -> Dictionary:
	var cuts: Dictionary = SwordFlow.move_clips(
		WeaponPoses.Hold.SHIELD, "espada_curta", FighterMoves.Moveset.CUT
	)

	cuts.merge(LeapChop.move_clips(WeaponPoses.Hold.SHIELD, "espada_curta"))

	return cuts


func _press(action: StringName) -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true

	return press
