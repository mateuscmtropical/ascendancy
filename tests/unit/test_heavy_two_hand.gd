extends GutTest
## Estilo de duas mãos por classe de arma (WeaponStyles + WeaponPoses + WeaponHands) e matemática
## pura do LeftArmGrip: clava, machado e maça têm estilo HEAVY (com fallback automático para os
## clipes *_2H atuais enquanto os clipes pesados não existem no melee.glb), sem mexer em
## balanceamento nem na adaga.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEAVY_WEAPONS: Array[String] = ["clava", "machado", "maca"]
const STANDARD_WEAPONS: Array[String] = ["espada_curta", "espada_longa", "adaga", "lanca", ""]
const TWO_HAND_STANCES: Array[StringName] = [
	&"combat/Fight_Idle",
	&"ual1/Idle",
	&"ual1/Walk",
	&"ual1/Jog_Fwd",
	&"ual1/Sprint",
	&"combat/Jump_Air",
	&"ual1/Jump_Land",
]


func test_heavy_weapons_get_heavy_style_and_other_weapons_stay_standard() -> void:
	for weapon in HEAVY_WEAPONS:
		assert_eq(WeaponStyles.style_of(weapon), WeaponStyles.Style.HEAVY, weapon)

	for weapon in STANDARD_WEAPONS:
		assert_eq(WeaponStyles.style_of(weapon), WeaponStyles.Style.STANDARD, weapon)


func test_heavy_weapons_fall_back_to_existing_clips_when_heavy_clips_are_absent(
	weapon: String = use_parameters(HEAVY_WEAPONS)
) -> void:
	var missing: Callable = func(_clip: StringName) -> bool: return false

	for stance in TWO_HAND_STANCES:
		var fallback: StringName = (
			WeaponPoses.STANCE_CLIPS_BY_HOLD[WeaponPoses.Hold.TWO_HAND][stance]
		)

		assert_eq(
			WeaponStyles.stance_clip(weapon, stance, fallback, missing),
			fallback,
			"%s %s falls back" % [weapon, stance]
		)

	assert_eq(WeaponStyles.move_clips(weapon, missing), {})
	assert_eq(WeaponStyles.available_clips(missing), [])


func test_heavy_weapons_resolve_to_heavy_clips_once_baked(
	weapon: String = use_parameters(HEAVY_WEAPONS)
) -> void:
	var present: Callable = func(_clip: StringName) -> bool: return true
	var resolved_moves: Dictionary[FighterMoves.Move, StringName] = WeaponStyles.move_clips(
		weapon, present
	)

	for stance in TWO_HAND_STANCES:
		var fallback: StringName = (
			WeaponPoses.STANCE_CLIPS_BY_HOLD[WeaponPoses.Hold.TWO_HAND][stance]
		)

		assert_eq(
			WeaponStyles.stance_clip(weapon, stance, fallback, present),
			WeaponStyles.HEAVY_STANCE_CLIPS[stance],
			"%s %s uses heavy clip" % [weapon, stance]
		)

	assert_eq(resolved_moves, WeaponStyles.HEAVY_MOVE_CLIPS)
	assert_eq(
		WeaponStyles.available_clips(present).size(),
		WeaponStyles.HEAVY_STANCE_CLIPS.size() + WeaponStyles.HEAVY_MOVE_CLIPS.size()
	)


func test_standard_weapons_never_take_heavy_clips(
	weapon: String = use_parameters(STANDARD_WEAPONS)
) -> void:
	var present: Callable = func(_clip: StringName) -> bool: return true

	for stance in TWO_HAND_STANCES:
		var fallback: StringName = (
			WeaponPoses.STANCE_CLIPS_BY_HOLD[WeaponPoses.Hold.TWO_HAND][stance]
		)

		assert_eq(WeaponStyles.stance_clip(weapon, stance, fallback, present), fallback, weapon)

	assert_eq(WeaponStyles.move_clips(weapon, present), {})


func test_weapon_hands_uses_valid_clips_for_heavy_weapons_in_two_hands(
	weapon: String = use_parameters(HEAVY_WEAPONS)
) -> void:
	var player: PlayerController = await _two_handed_player(weapon)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var poser: MeleePoser = MeleePoser.new()

	add_child_autofree(poser)

	for stance in TWO_HAND_STANCES:
		var clip: StringName = hands.clip_for(stance)

		assert_true(poser.has_clip(clip), "%s %s -> %s exists" % [weapon, stance, clip])

	assert_true(
		poser.has_clip(fighter.animation_of(UnarmedFighter.Move.SLASH_PLUNGE)),
		"%s plunge clip exists" % weapon
	)


## A adaga fica numa mão só (decisão do dono de 15/12: curta demais para a segunda mão).
func test_club_has_its_own_moveset_and_dagger_stays_in_one_hand() -> void:
	var player: PlayerController = await _two_handed_player("adaga")
	var hands: WeaponHands = player.get_node("WeaponHands")

	assert_eq(ItemCatalog.moveset_of(&"clava"), FighterMoves.Moveset.CLUB)
	assert_false(hands.is_two_handed(), "the grip key does nothing on the dagger")


func test_left_arm_grip_math_produces_right_handed_aligned_basis_and_exact_reach() -> void:
	var blade: Vector3 = Vector3(-0.3, 0.8, 0.5).normalized()
	var forearm: Vector3 = Vector3(-0.7, -0.2, 0.6).normalized()
	var hand_basis: Basis = LeftArmGrip.grip_hand_basis(blade, forearm)
	var root: Vector3 = Vector3(0.2, 1.4, 0.0)
	var target: Vector3 = Vector3(0.0, 1.15, 0.32)
	var pole: Vector3 = Vector3(0.9, -0.6, -0.2).normalized()
	var bend: PackedVector3Array = LeftArmGrip.solve_two_bone(root, target, 0.25, 0.24, pole)
	var elbow: Vector3 = bend[0]
	var wrist: Vector3 = bend[1]

	assert_almost_eq(hand_basis.determinant(), 1.0, 0.001, "right-handed basis")
	assert_almost_eq(hand_basis.z.dot(blade), 1.0, 0.001, "+Z aligns with weapon axis")
	assert_almost_eq(hand_basis.y.dot(blade), 0.0, 0.001, "+Y perpendicular to weapon axis")
	assert_almost_eq(root.distance_to(elbow), 0.25, 0.001, "upper arm length preserved")
	assert_almost_eq(elbow.distance_to(wrist), 0.24, 0.001, "forearm length preserved")
	assert_almost_eq(wrist.distance_to(target), 0.0, 0.001, "wrist reaches target")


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
	await wait_process_frames(2)

	return player


func _press(action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = true

	return event
