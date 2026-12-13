extends GutTest
## O escudo como no Elden Ring: saca sozinho e a mão direita soca; E + clique esquerdo põe a espada
## nas duas mãos (o escudo vai às costas), E + clique direito o escudo nas duas mãos (a espada volta
## à bainha) e o golpe vira a pancada de escudo; o clique do E não golpeia, e o E sozinho abre a
## mochila quando sobe, não quando desce.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const PUNCH_ACTION: StringName = &"attack_punch"


func after_each() -> void:
	Input.action_release(WeaponHands.GRIP_KEY_ACTION)
	WeaponHands.grip_combo_used = false
	get_tree().paused = false


func test_the_shield_alone_draws_and_the_right_hand_punches() -> void:
	var player: PlayerController = await _spawn_player()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	(player.get_node("Inventory") as Inventory).unequip(&"espada_curta")
	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)
	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.05)

	assert_true(hands.is_armed(), "drawn with the shield only")
	assert_eq(hands.hold(), WeaponPoses.Hold.SHIELD_ONLY)
	assert_eq(_bones_of(player), [WeaponHands.OFF_BONE], "the buckler in the left hand")

	await wait_seconds(1.0)
	hands.take_input(_press(PUNCH_ACTION), true)

	assert_eq(fighter.current_attack(), UnarmedFighter.Attack.PUNCH, "the free right hand punches")


func test_e_and_left_click_two_hand_the_sword_and_sling_the_shield() -> void:
	var player: PlayerController = await _armed_player()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	Input.action_press(WeaponHands.GRIP_KEY_ACTION)
	hands.take_input(_press(PUNCH_ACTION), true)
	await wait_frames(1)

	assert_has(_bones_of(player), WeaponHands.OFF_BONE, "the arm is still taking it to the back")
	assert_false(hands.is_two_handed(), "the grip changes when the hand lets the buckler go")

	await wait_seconds(WeaponPoses.SHEATHE_GRAB_SECONDS + 0.05)

	assert_true(hands.is_two_handed())
	assert_eq(hands.hold(), WeaponPoses.Hold.TWO_HAND)
	assert_has(_bones_of(player), WeaponHands.MAIN_BONE, "the sword in hand")
	assert_has(_bones_of(player), WeaponMounts.BACK_BONE, "the buckler on the back")
	assert_false(fighter.is_attacking(), "the click of the combo does not cut")
	assert_true(WeaponHands.grip_combo_used, "the E that goes up keeps the bag shut")

	await wait_seconds(0.4)
	hands.take_input(_press(PUNCH_ACTION), true)
	await wait_frames(1)

	assert_has(_bones_of(player), WeaponMounts.BACK_BONE, "the hand is still reaching for it")

	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.05)

	assert_false(hands.is_two_handed(), "again: back to one hand and the shield")
	assert_has(_bones_of(player), WeaponHands.OFF_BONE)
	assert_false(fighter.is_attacking(), "neither click of the combo cuts")


func test_e_and_right_click_two_hand_the_shield_and_the_blow_bashes() -> void:
	var player: PlayerController = await _armed_player()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	Input.action_press(WeaponHands.GRIP_KEY_ACTION)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	Input.action_release(WeaponHands.GRIP_KEY_ACTION)
	await wait_frames(1)

	assert_has(_bones_of(player), WeaponHands.MAIN_BONE, "the sword is still going to the sheath")

	await wait_seconds(WeaponPoses.SHEATHE_GRAB_SECONDS + 0.05)

	assert_eq(hands.hold(), WeaponPoses.Hold.SHIELD_TWO_HAND)
	assert_has(_bones_of(player), WeaponHands.OFF_BONE, "the buckler in hand")
	assert_has(_bones_of(player), WeaponMounts.SHEATH_BONE, "the sword in the sheath")
	assert_false(fighter.is_blocking(), "the click of the combo does not raise the shield")

	await wait_seconds(0.4)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_true(fighter.is_blocking(), "without E the button raises the shield")
	assert_eq(hands.clip_for(&"ual1/Walk"), &"melee/Block_Walk_Shield_2H", "two-hand guard step")

	hands.take_input(_release(WeaponHands.BLOCK_ACTION), true)
	await wait_seconds(0.3)
	hands.take_input(_press(PUNCH_ACTION), true)

	assert_eq(fighter.current_attack(), UnarmedFighter.Attack.BASH)


func test_a_blow_asked_during_the_grip_change_waits_for_the_swap() -> void:
	var player: PlayerController = await _armed_player()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	Input.action_press(WeaponHands.GRIP_KEY_ACTION)
	hands.take_input(_press(PUNCH_ACTION), true)
	Input.action_release(WeaponHands.GRIP_KEY_ACTION)
	await wait_frames(1)
	hands.take_input(_press(PUNCH_ACTION), true)

	assert_false(fighter.is_attacking(), "the buckler is not on the back yet")

	await wait_seconds(WeaponPoses.SHEATHE_GRAB_SECONDS + 0.05)

	assert_true(hands.is_two_handed(), "the grip did change")
	assert_true(fighter.is_attacking(), "and the blow left from the new grip")


func test_a_tap_of_e_opens_the_bag_on_release_and_e_with_a_click_does_not() -> void:
	var screen: InventoryScreen = InventoryScreen.new()

	screen.inventory = Inventory.new()
	add_child_autofree(screen.inventory)
	add_child_autofree(screen)
	_send(WeaponHands.GRIP_KEY_ACTION, true)

	assert_false(screen.visible, "not on the way down")

	_send(WeaponHands.GRIP_KEY_ACTION, false)

	assert_true(screen.visible, "on the way up")

	_send(WeaponHands.GRIP_KEY_ACTION, true)
	_send(WeaponHands.GRIP_KEY_ACTION, false)

	assert_false(screen.visible, "E closes it again")

	_send(WeaponHands.GRIP_KEY_ACTION, true)
	WeaponHands.grip_combo_used = true
	_send(WeaponHands.GRIP_KEY_ACTION, false)

	assert_false(screen.visible, "E + click changed the grip: the bag stays shut")


func _armed_player() -> PlayerController:
	var player: PlayerController = await _spawn_player()

	(player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	await wait_frames(1)

	return player


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_frames(2)

	return player


func _bones_of(player: PlayerController) -> Array:
	var skeleton: Skeleton3D = (player.get_node("CharacterModel") as CharacterModel).skeleton()

	return skeleton.get_children().filter(_holds_a_weapon).map(_bone_of)


func _holds_a_weapon(child: Node) -> bool:
	return child is BoneAttachment3D and child.find_child("grip_main", true, false) != null


func _bone_of(holder: BoneAttachment3D) -> StringName:
	return holder.bone_name


func _press(action: StringName) -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true

	return press


func _release(action: StringName) -> InputEventAction:
	var release: InputEventAction = _press(action)

	release.pressed = false

	return release


func _send(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
