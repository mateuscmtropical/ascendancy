extends GutTest
## Sem escudo o botão do escudo põe a espada nas duas mãos (golpe 30% mais forte, mão esquerda no
## cabo nos clipes de duas mãos, melee/*_2H); com escudo ele só ergue o escudo; guardar a espada
## ou pegar escudo desfaz.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")


func test_without_a_shield_the_block_button_toggles_both_hands() -> void:
	var player: PlayerController = await _armed_player_without_shield()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_true(hands.is_two_handed())
	assert_almost_eq(fighter.grip_power, WeaponPoses.TWO_HAND_POWER, 0.001)
	assert_false(fighter.is_blocking(), "no shield to raise")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_false(hands.is_two_handed())
	assert_almost_eq(fighter.grip_power, 1.0, 0.001)


func test_the_left_hand_reaches_the_hilt() -> void:
	var player: PlayerController = await _armed_player_without_shield()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var model: CharacterModel = player.get_node("CharacterModel")
	var right: Vector3
	var left: Vector3

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_seconds(WeaponHands.HOLD_BLEND_SECONDS + 0.2)
	right = model.hand_point(&"hand_r")
	left = model.hand_point(&"hand_l")

	assert_lt(left.distance_to(right), 0.2, "both hands on the short hilt")


func test_with_a_shield_the_button_only_blocks() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var hands: WeaponHands

	add_child_autofree(player)
	await wait_frames(2)
	hands = player.get_node("WeaponHands")
	hands.set_armed(true)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

	assert_false(hands.is_two_handed())
	assert_true((player.get_node("UnarmedFighter") as UnarmedFighter).is_blocking())


func test_sheathing_or_taking_a_shield_lets_go() -> void:
	var player: PlayerController = await _armed_player_without_shield()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var inventory: Inventory = player.get_node("Inventory")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	inventory.equip(&"broquel")

	assert_false(hands.is_two_handed(), "a shield takes the left hand")

	inventory.unequip(&"broquel")
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	hands.set_armed(false)

	assert_false(hands.is_two_handed(), "sheathed")
	assert_almost_eq((player.get_node("UnarmedFighter") as UnarmedFighter).grip_power, 1.0, 0.001)


func _armed_player_without_shield() -> PlayerController:
	var player: PlayerController = PLAYER_SCENE.instantiate()

	add_child_autofree(player)
	await wait_frames(2)
	(player.get_node("Inventory") as Inventory).unequip(&"broquel")
	(player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	await wait_frames(1)

	return player


func _press(action: StringName) -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true

	return press
