extends GutTest
## Duas mãos nas armas que não são espada (TwoHandGrip): a mão esquerda vai por IK à segunda
## pegada do glb (grip_off) em todo clipe de duas mãos; nas espadas o braço segue o clipe, sem IK.
## A lança também segue o clipe (segunda pegada fora do alcance): a mão fica na haste.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TwoHandClips: GDScript = preload("res://tests/unit/test_two_hand_clips.gd")
const OTHER_WEAPONS: Array[String] = ["clava", "machado", "maca", "adaga"]
const CLIP_WEAPONS: Array[String] = ["espada_curta", "espada_longa", "lanca"]
const SPEAR: String = "lanca"
const LEFT_HAND: StringName = &"hand_l"
## Do pulso esquerdo à segunda pegada (a palma fica uns 8 cm à frente do pulso).
const MAX_HAND_TO_GRIP: float = 0.2
## Momentos medidos em cada clipe, em fração da duração.
const MOMENTS: Array[float] = [0.0, 0.25, 0.5, 0.75, 0.95]
const IK_NODE: String = "LeftArmGrip"


func test_the_left_hand_stays_on_the_second_grip_through_every_two_handed_clip(
	weapon: String = use_parameters(OTHER_WEAPONS)
) -> void:
	var player: PlayerController = await _two_handed_player(weapon)
	var model: CharacterModel = player.get_node("CharacterModel")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_true(grip.is_correcting(), "%s: the arm goes by IK" % weapon)

	for clip: StringName in TwoHandClips.TWO_HAND_CLIPS:
		var widest: float = await _widest_gap(player, clip)

		assert_lt(widest, MAX_HAND_TO_GRIP, "%s in %s: left hand off the grip" % [weapon, clip])

	assert_eq(model.skeleton().find_children(IK_NODE, "TwoBoneIK3D", false, false).size(), 1)


func test_the_clips_alone_leave_the_axe_hand_farther_from_its_grip() -> void:
	var player: PlayerController = await _two_handed_player("machado")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")
	var with_ik: float = await _widest_gap(player, &"melee/Idle_Armed_2H")

	grip.set_process(false)
	grip.detach()

	assert_gt(await _widest_gap(player, &"melee/Idle_Armed_2H"), with_ik + 0.05)


func test_the_spear_hand_stays_on_the_shaft_through_every_two_handed_clip() -> void:
	var player: PlayerController = await _two_handed_player(SPEAR)
	var widest: float = 0.0

	for clip: StringName in TwoHandClips.TWO_HAND_CLIPS:
		widest = maxf(widest, await _widest_gap(player, clip, _off_the_shaft))

	assert_lt(widest, MAX_HAND_TO_GRIP, "left hand off the spear shaft")


func test_swords_and_the_spear_keep_the_arm_of_the_clip(
	sword: String = use_parameters(CLIP_WEAPONS)
) -> void:
	var player: PlayerController = await _two_handed_player(sword)
	var model: CharacterModel = player.get_node("CharacterModel")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_false(grip.is_correcting(), sword)
	assert_eq(model.skeleton().find_children(IK_NODE, "TwoBoneIK3D", false, false).size(), 0)


func test_only_weapons_with_the_second_grip_elsewhere_need_the_correction(
	weapon: String = use_parameters(OTHER_WEAPONS + CLIP_WEAPONS)
) -> void:
	var glb: Node3D = (load(WeaponHands.WEAPON_PATH % weapon) as PackedScene).instantiate()

	assert_eq(TwoHandGrip.needs_correction(glb), OTHER_WEAPONS.has(weapon), weapon)
	glb.free()


func test_one_hand_sheathing_and_the_shield_let_the_arm_go() -> void:
	var player: PlayerController = await _two_handed_player("machado")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var inventory: Inventory = player.get_node("Inventory")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_process_frames(2)

	assert_false(grip.is_correcting(), "one hand")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_process_frames(2)

	assert_true(grip.is_correcting(), "two hands again")

	inventory.equip(&"broquel")
	await wait_process_frames(2)

	assert_false(grip.is_correcting(), "shield in the left hand")

	inventory.unequip(&"broquel")
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_process_frames(2)

	assert_true(grip.is_correcting(), "two hands without the shield")

	hands.set_armed(false)
	await wait_process_frames(2)

	assert_false(grip.is_correcting(), "sheathed")


## The sheathe key puts the weapon away with the animation and frees its node while the hold is
## still two hands: the arm must let go instead of following a freed weapon.
func test_sheathing_with_the_key_in_two_hands_lets_the_arm_go(
	weapon: String = use_parameters(OTHER_WEAPONS)
) -> void:
	var player: PlayerController = await _two_handed_player(weapon)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_true(grip.is_correcting(), "two hands before the sheathe")

	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)
	await wait_seconds(1.5)

	assert_false(hands.is_armed(), "sheathed")
	assert_false(grip.is_correcting(), "no arm IK on a sheathed weapon")
	assert_null(player.get_node("CharacterModel").skeleton().get_node_or_null(IK_NODE))


func test_changing_weapon_in_two_hands_follows_the_new_weapon() -> void:
	var player: PlayerController = await _two_handed_player("maca")
	var inventory: Inventory = player.get_node("Inventory")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	inventory.add_item(&"espada_curta", 1)
	inventory.equip(&"espada_curta")
	await wait_process_frames(3)

	assert_false(grip.is_correcting(), "a sword needs no IK")

	inventory.equip(&"maca")
	await wait_process_frames(3)

	assert_eq((player.get_node("WeaponHands") as WeaponHands).is_two_handed(), grip.is_correcting())


## O maior afastamento do pulso esquerdo à segunda pegada da arma ao longo do clipe.
func _widest_gap(
	player: PlayerController, clip: StringName, gap: Callable = _off_the_second_grip
) -> float:
	var model: CharacterModel = player.get_node("CharacterModel")
	var length: float = model.animation_length(clip)
	var widest: float = 0.0

	for moment: float in MOMENTS:
		model.play_animation(clip, 0.0, 0.0, maxf(moment * length, 0.001))
		await wait_process_frames(3)
		widest = maxf(widest, gap.call(model))

	return widest


func _off_the_second_grip(model: CharacterModel) -> float:
	return model.hand_point(LEFT_HAND).distance_to(_marker(model, TwoHandGrip.OFF_GRIP_MARKER))


## Do pulso esquerdo à haste (da segunda pegada à base da lâmina).
func _off_the_shaft(model: CharacterModel) -> float:
	var hand: Vector3 = model.hand_point(LEFT_HAND)
	var on_shaft: Vector3 = Geometry3D.get_closest_point_to_segment(
		hand,
		_marker(model, TwoHandGrip.OFF_GRIP_MARKER),
		_marker(model, WeaponHands.BLADE_BASE_MARKER)
	)

	return hand.distance_to(on_shaft)


func _marker(model: CharacterModel, marker: String) -> Vector3:
	var held: Array[Node] = model.skeleton().get_children().filter(_is_main_hand)

	return (held[0].find_child(marker, true, false) as Node3D).global_position


func _is_main_hand(node: Node) -> bool:
	return (
		node is BoneAttachment3D
		and (node as BoneAttachment3D).bone_name == WeaponHands.MAIN_BONE
		and node.get_child_count() > 0
		and not node.is_queued_for_deletion()
	)


## Jogador no chão, sem escudo, com a arma sacada nas duas mãos.
func _two_handed_player(weapon: String) -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var inventory: Inventory
	var hands: WeaponHands

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(2)
	inventory = player.get_node("Inventory")
	hands = player.get_node("WeaponHands")
	inventory.unequip(&"broquel")
	inventory.add_item(StringName(weapon), 1)
	inventory.equip(StringName(weapon))
	hands.set_armed(true)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_process_frames(3)

	return player


func _press(action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = true

	return event
