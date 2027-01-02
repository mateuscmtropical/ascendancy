extends GutTest
## The hero with a weapon in each hand (P50, the power stance of Elden Ring): both on the body and
## in the fists, the shield button strikes with both if they are of a kind and with the left one
## alone if not, and there is no guard.

# gdlint: disable=constant-name
const Attack = UnarmedFighter.Attack
# gdlint: enable=constant-name
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const OFF: ItemCatalog.Slot = ItemCatalog.Slot.OFF_HAND
const PUNCH_ACTION: StringName = &"attack_punch"
const GRIP_TOLERANCE: float = 0.12
## Longer than any gesture of changing place.
const GESTURE_SECONDS: float = 1.4

var _player: PlayerController
var _hands: WeaponHands
var _fighter: UnarmedFighter
var _inventory: Inventory


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_hands = _player.get_node("WeaponHands")
	_fighter = _player.get_node("UnarmedFighter")
	_inventory = _player.get_node("Inventory")
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release(WeaponHands.GRIP_KEY_ACTION)
	WeaponHands.grip_combo_used = false


func test_two_daggers_sit_in_both_fists_and_hang_at_both_hips() -> void:
	await _wear(&"adaga", &"adaga")

	assert_eq(_weapons_on(WeaponMounts.SHEATH_BONE).size(), 2, "both hang from the belt")
	assert_gt(
		_side_of(_weapons_on(WeaponMounts.SHEATH_BONE)[1]), 0.0, "the right one's at the left"
	)
	assert_lt(
		_side_of(_weapons_on(WeaponMounts.SHEATH_BONE)[0]), 0.0, "the left one's at the right"
	)

	_hands.set_armed(true)
	await wait_physics_frames(2)

	assert_eq(_hands.hold(), WeaponPoses.Hold.DUAL)
	_assert_in_fist(WeaponHands.MAIN_BONE)
	_assert_in_fist(WeaponHands.OFF_BONE)


func test_both_blades_point_the_same_way_out_of_their_fists() -> void:
	await _wear(&"espada_curta", &"espada_longa")
	_hands.set_armed(true)
	await wait_physics_frames(2)

	for bone: StringName in [WeaponHands.MAIN_BONE, WeaponHands.OFF_BONE]:
		var weapon: Node3D = _weapons_on(bone)[0]
		var fist: Basis = (weapon.get_parent() as Node3D).global_basis.orthonormalized()

		assert_almost_eq(weapon.global_basis.y.normalized().dot(fist.z), 1.0, 0.01, "%s" % bone)


func test_the_shield_button_strikes_with_two_of_a_kind() -> void:
	await _armed_with(&"espada_curta", &"espada_longa")
	_press(WeaponHands.BLOCK_ACTION)

	assert_eq(_fighter.current_attack(), Attack.TWIN)
	assert_eq(await _clip_shown(), &"twin_flow/Fall")
	assert_false(_fighter.is_blocking(), "nothing to guard with")
	assert_false(_hands.is_two_handed())


func test_the_shield_button_strikes_with_the_left_one_of_two_kinds() -> void:
	var stab: Impact

	await _armed_with(&"machado", &"adaga")
	_press(WeaponHands.BLOCK_ACTION)
	stab = _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.FORWARD)

	assert_eq(_fighter.current_attack(), Attack.OFF_SLASH)
	assert_has(FighterMoves.CHAIN_BY_MOVESET[FighterMoves.Moveset.STAB], _fighter.current_move())
	assert_almost_eq(stab.energy, _energy_with(&"adaga"), 0.01, "the dagger's blow, not the axe's")
	assert_false(_fighter.wields_heavy_weapon(), "the axe does not root the feet here")
	assert_eq(await _clip_shown(), &"twin_solo/Thrust_Off", "the left arm strikes")


func test_the_cut_button_still_strikes_with_the_right_one() -> void:
	await _armed_with(&"machado", &"adaga")
	_press(PUNCH_ACTION)

	assert_eq(_fighter.current_attack(), Attack.SLASH)
	assert_has(FighterMoves.CHAIN_BY_MOVESET[FighterMoves.Moveset.SMASH], _fighter.current_move())
	assert_true(_fighter.wields_heavy_weapon())


func test_a_weapon_only_in_the_left_hand_leaves_the_right_fist_to_punch() -> void:
	await _armed_with(&"", &"espada_curta")
	_press(PUNCH_ACTION)

	assert_eq(_fighter.current_attack(), Attack.PUNCH)

	_fighter.cancel()
	_press(WeaponHands.BLOCK_ACTION)

	assert_eq(_fighter.current_attack(), Attack.OFF_SLASH)


func test_holding_the_shield_button_turns_the_blow_of_both_heavy() -> void:
	await _armed_with(&"adaga", &"adaga")
	_press(WeaponHands.BLOCK_ACTION)
	_fighter.advance(0.1)
	_fighter.advance(0.1)

	assert_true(FighterMoves.HEAVY_MOVES.has(_fighter.current_move()))
	assert_eq(_fighter.current_attack(), Attack.TWIN)

	_release(WeaponHands.BLOCK_ACTION)

	assert_false(_fighter.is_slash_held)


func test_e_and_click_puts_the_right_one_in_both_hands_and_the_left_one_on_the_belt() -> void:
	await _armed_with(&"espada_curta", &"espada_longa")
	Input.action_press(WeaponHands.GRIP_KEY_ACTION)
	_press(PUNCH_ACTION)
	Input.action_release(WeaponHands.GRIP_KEY_ACTION)
	await wait_seconds(GESTURE_SECONDS)

	assert_eq(_hands.hold(), WeaponPoses.Hold.TWO_HAND)
	assert_eq(_weapons_on(WeaponMounts.SHEATH_BONE).size(), 1)
	assert_eq(_weapons_on(WeaponHands.OFF_BONE).size(), 0)

	_press(WeaponHands.BLOCK_ACTION)
	await wait_seconds(GESTURE_SECONDS)

	assert_eq(_hands.hold(), WeaponPoses.Hold.DUAL, "the shield button brings the left one back")
	assert_eq(_weapons_on(WeaponHands.OFF_BONE).size(), 1)


func test_a_blow_of_both_asked_during_the_draw_comes_out_at_the_grab() -> void:
	await _wear(&"adaga", &"adaga")
	_hands.toggle_drawn()
	_press(WeaponHands.BLOCK_ACTION)

	assert_false(_fighter.is_attacking())

	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.1)

	assert_eq(_fighter.current_attack(), Attack.TWIN)
	assert_true(_fighter.is_attacking())


func test_each_blade_leaves_its_ribbon() -> void:
	var saw_main: bool = false
	var saw_off: bool = false

	await _armed_with(&"adaga", &"adaga")
	_press(WeaponHands.BLOCK_ACTION)
	_release(WeaponHands.BLOCK_ACTION)

	while _fighter.is_attacking():
		await get_tree().process_frame
		saw_main = saw_main or _hands._carried.main_trail.is_fading()
		saw_off = saw_off or _hands._carried.off_trail.is_fading()

	assert_true(saw_main and saw_off, "a blow of both draws two ribbons")


func test_the_hero_stands_in_the_guard_of_two_weapons() -> void:
	await _armed_with(&"espada_curta", &"espada_longa")

	assert_eq(await _clip_shown(), &"twin/Rest")


func test_a_pair_is_as_slow_and_as_short_as_its_worse_weapon() -> void:
	var pair: WieldedWeapon = WieldedWeapon.pair(
		WieldedWeapon.of(&"espada_curta"), WieldedWeapon.of(&"espada_longa")
	)

	assert_almost_eq(pair.power, 1.1 * WieldedWeapon.TWIN_POWER, 0.001)
	assert_almost_eq(pair.reach, 0.0, 0.001)
	assert_almost_eq(pair.speed, 0.9, 0.001)
	assert_almost_eq(pair.weight, 5.0, 0.001)


func test_a_shield_in_the_left_hand_still_guards() -> void:
	_hands.set_armed(true)
	_press(WeaponHands.BLOCK_ACTION)

	assert_eq(_hands.hold(), WeaponPoses.Hold.SHIELD)
	assert_true(_fighter.is_blocking())
	assert_false(_fighter.is_attacking())


func _wear(right: StringName, left: StringName) -> void:
	_inventory.unequip(&"broquel")
	_inventory.unequip(&"espada_curta")

	if right != &"":
		_inventory.add_item(right, 1)
		_inventory.equip(right)

	_inventory.add_item(left, 1)
	_inventory.equip(left, OFF)
	await wait_physics_frames(2)


func _armed_with(right: StringName, left: StringName) -> void:
	await _wear(right, left)
	_hands.set_armed(true)
	await wait_physics_frames(1)


## What the body plays a frame later.
func _clip_shown() -> StringName:
	await wait_physics_frames(2)

	return (_player.get_node("CharacterModel") as CharacterModel).current_animation()


func _energy_with(item: StringName) -> float:
	var alone: UnarmedFighter = autofree(UnarmedFighter.new())

	alone.weapon = WieldedWeapon.of(item)
	alone.request_attack(Attack.SLASH)

	return alone.impact_of(alone.current_move(), Vector3.ZERO, Vector3.FORWARD).energy


## The weapons (not the scabbards) on a bone, in the order they were put there: the left hand's
## first.
func _weapons_on(bone: StringName) -> Array:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()

	return skeleton.get_children().filter(_is_weapon_on.bind(bone)).map(WeaponMounts.weapon_of)


func _is_weapon_on(child: Node, bone: StringName) -> bool:
	return (
		child is BoneAttachment3D
		and child.bone_name == bone
		and not child.is_queued_for_deletion()
		and child.get_child_count() > 0
		and not WeaponMounts.weapon_of(child).has_meta(WeaponMounts.SCABBARD_META)
		and child.find_child(WeaponHands.GRIP_MARKER, true, false) != null
	)


## Metres to the left of the body's middle.
func _side_of(weapon: Node3D) -> float:
	return (_player.get_node("CharacterModel") as Node3D).to_local(weapon.global_position).x


func _assert_in_fist(bone: StringName) -> void:
	var weapons: Array = _weapons_on(bone)

	assert_eq(weapons.size(), 1, "one weapon in %s" % bone)

	var grip: Node3D = (weapons[0] as Node3D).find_child(WeaponHands.GRIP_MARKER, true, false)
	var fist: Vector3 = ((weapons[0] as Node3D).get_parent() as Node3D).global_position

	assert_lt(grip.global_position.distance_to(fist), GRIP_TOLERANCE)


func _press(action: StringName) -> void:
	_send(action, true)


func _release(action: StringName) -> void:
	_send(action, false)


func _send(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_down
	_hands.take_input(event, true)
