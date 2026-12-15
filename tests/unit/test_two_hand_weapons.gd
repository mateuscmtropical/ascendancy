extends GutTest
## Duas mãos nas armas. Clava, machado e maça têm a segunda pegada (grip_off) onde os clipes
## melee/*_2H põem a palma esquerda, como as espadas: o braço segue o clipe e a palma fica no
## cabo sem modificador. A adaga não entra em duas mãos (ItemCatalog.allows_two_hands). O
## LeftArmGrip, que leva a palma a uma segunda pegada noutro ponto do cabo no mesmo quadro
## (sem atraso), alinhando a mão ao cabo e o cotovelo ao tronco, é medido ligado à mão na adaga,
## a única arma com o grip_off fora do lugar do clipe. A lança segue o clipe (segunda pegada fora
## do alcance): a mão fica na haste.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TwoHandClips: GDScript = preload("res://tests/unit/test_two_hand_clips.gd")
const OTHER_WEAPONS: Array[String] = ["adaga"]
const HEAVY_WEAPONS: Array[String] = ["clava", "machado", "maca"]
const CLIP_WEAPONS: Array[String] = [
	"espada_curta", "espada_longa", "lanca", "clava", "machado", "maca"
]
const SPEAR: String = "lanca"
const LEFT_HAND: StringName = &"hand_l"
const LEFT_ELBOW: StringName = &"lowerarm_l"
const LEFT_SHOULDER: StringName = &"upperarm_l"
## Folga máxima da palma esquerda até grip_off (número do Neon, dono não escolheu; bem abaixo dos
## 20 cm antigos do pulso).
const MAX_PALM_TO_GRIP: float = 0.03
## Alinhamento mínimo do +Z da mão esquerda com o eixo +Y da arma (cos ~11 graus; número do Neon,
## dono não escolheu).
const MIN_HAND_ALIGNMENT: float = 0.98
## Do pulso esquerdo à haste da lança (segue o clipe, sem modificador).
const MAX_SPEAR_HAND_TO_SHAFT: float = 0.2
## Momentos medidos em cada clipe, em fração da duração.
const MOMENTS: Array[float] = [0.0, 0.25, 0.5, 0.75, 0.95]
const MODIFIER_NODE: String = "LeftArmGrip"
## Clipes extras de golpe em duas mãos além dos da espada (TwoHandClips.TWO_HAND_CLIPS).
const EXTRA_CLIPS_BY_WEAPON: Dictionary[String, Array] = {
	"clava": [&"melee/Great_Heavy", &"melee/Great_Run_Slash"],
	"machado": [&"melee/Great_Smash", &"melee/Great_Heavy", &"melee/Great_Run_Slash"],
	"maca": [&"melee/Great_Smash", &"melee/Great_Heavy", &"melee/Great_Run_Slash"],
}


func test_the_left_palm_stays_aligned_on_the_second_grip_through_every_clip(
	weapon: String = use_parameters(OTHER_WEAPONS)
) -> void:
	var player: PlayerController = await _player_with_forced_grip(weapon)
	var model: CharacterModel = player.get_node("CharacterModel")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")
	var clips: Array[StringName] = _clips_for(weapon)

	assert_true(grip.is_correcting(), "%s: the arm uses LeftArmGrip" % weapon)

	for clip: StringName in clips:
		var worst: Vector2 = await _worst_gap_and_alignment(player, clip)

		assert_lt(worst.x, MAX_PALM_TO_GRIP, "%s in %s: left palm off grip_off" % [weapon, clip])
		assert_gt(
			worst.y,
			MIN_HAND_ALIGNMENT,
			"%s in %s: left hand misaligned with shaft" % [weapon, clip]
		)

	var modifiers: Array[Node] = model.skeleton().find_children(
		MODIFIER_NODE, "SkeletonModifier3D", false, false
	)

	assert_eq(modifiers.size(), 1)
	assert_true(modifiers[0] is LeftArmGrip)


## Regressão A22: com a segunda pegada acima da mão direita (cabo curto) o braço esticado ficava
## a 4-5 cm do cabo nos cortes; com o cabo longo o clipe sozinho fecha a mão no grip_off.
func test_the_clip_alone_closes_the_left_palm_on_the_heavy_grips(
	weapon: String = use_parameters(HEAVY_WEAPONS)
) -> void:
	var player: PlayerController = await _two_handed_player(weapon)
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_false(grip.is_correcting(), "%s: the arm follows the clip" % weapon)

	for clip: StringName in _clips_for(weapon):
		var worst: Vector2 = await _worst_gap_and_alignment(player, clip)

		assert_lt(worst.x, MAX_PALM_TO_GRIP, "%s in %s: left palm off grip_off" % [weapon, clip])
		assert_gt(
			worst.y,
			MIN_HAND_ALIGNMENT,
			"%s in %s: left hand misaligned with shaft" % [weapon, clip]
		)


func test_the_left_hand_tracks_a_fast_cut_without_one_frame_lag() -> void:
	var player: PlayerController = await _player_with_forced_grip("adaga")
	var model: CharacterModel = player.get_node("CharacterModel")
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[UnarmedFighter.Move.GREAT_DIAGONAL]

	model.play_animation(&"melee/Great_Diagonal", 0.0, 0.0, 0.001)
	await wait_process_frames(2)
	model.play_animation(&"melee/Great_Diagonal", 0.0, 0.0, strike)
	await wait_process_frames(1)

	assert_lt(_palm_gap(model), MAX_PALM_TO_GRIP, "must land on grip_off on the very first frame")
	assert_gt(_hand_alignment(model), MIN_HAND_ALIGNMENT, "hand aligned on the very first frame")


func test_the_elbow_pole_turns_with_the_chest() -> void:
	var player: PlayerController = await _player_with_forced_grip("adaga")
	var model: CharacterModel = player.get_node("CharacterModel")
	var skeleton: Skeleton3D = model.skeleton()
	var modifier: LeftArmGrip = skeleton.get_node(MODIFIER_NODE) as LeftArmGrip
	var cock_pole: Vector3
	var hold_pole: Vector3
	var elbow_out: Vector3

	model.play_animation(&"melee/Great_Diagonal", 0.0, 0.0, 0.3)
	await wait_process_frames(1)
	cock_pole = modifier.chest_elbow_pole(skeleton)

	model.play_animation(&"melee/Great_Diagonal", 0.0, 0.0, 0.57)
	await wait_process_frames(1)
	hold_pole = modifier.chest_elbow_pole(skeleton)
	elbow_out = _elbow_bend_direction(model)

	assert_gt(
		rad_to_deg(cock_pole.angle_to(hold_pole)),
		45.0,
		"elbow pole must turn as the chest winds and unwinds"
	)
	assert_gt(elbow_out.dot(hold_pole), 0.3, "solved elbow bends toward the chest-driven pole")


func test_the_left_hand_stays_on_the_grip_over_upper_body_and_accents() -> void:
	var player: PlayerController = await _player_with_forced_grip("adaga")
	var model: CharacterModel = player.get_node("CharacterModel")
	var skeleton: Skeleton3D = model.skeleton()
	var modifier: LeftArmGrip = skeleton.get_node(MODIFIER_NODE) as LeftArmGrip

	model.body_accents()
	model.play_upper_body(&"melee/Great_Diagonal", 0.0, 0.01, 0.4)
	# Com o processo da pegada parado (a adaga não entra em duas mãos no jogo) o teste faz o que
	# TwoHandGrip._process faz a cada quadro: o modificador volta a ser o último.
	skeleton.move_child(modifier, -1)
	await wait_process_frames(2)

	assert_eq(modifier.get_index(), skeleton.get_child_count() - 1, "LeftArmGrip runs last")
	assert_lt(_palm_gap(model), MAX_PALM_TO_GRIP, "palm stays on grip_off over UpperBodyOverlay")


func test_the_clips_alone_leave_the_dagger_hand_farther_from_its_grip() -> void:
	var player: PlayerController = await _player_with_forced_grip("adaga")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")
	var with_modifier: float = (await _worst_gap_and_alignment(player, &"melee/Idle_Armed_2H")).x

	grip.set_process(false)
	grip.detach()

	var without_modifier: float = (await _worst_gap_and_alignment(player, &"melee/Idle_Armed_2H")).x

	assert_gt(without_modifier, with_modifier + 0.02)


func test_the_spear_hand_stays_on_the_shaft_through_every_two_handed_clip() -> void:
	var player: PlayerController = await _two_handed_player(SPEAR)
	var widest: float = 0.0

	for clip: StringName in TwoHandClips.TWO_HAND_CLIPS:
		widest = maxf(widest, await _widest_spear_gap(player, clip))

	assert_lt(widest, MAX_SPEAR_HAND_TO_SHAFT, "left hand off the spear shaft")


func test_swords_and_the_spear_keep_the_arm_of_the_clip(
	sword: String = use_parameters(CLIP_WEAPONS)
) -> void:
	var player: PlayerController = await _two_handed_player(sword)
	var model: CharacterModel = player.get_node("CharacterModel")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_false(grip.is_correcting(), sword)
	assert_eq(
		model.skeleton().find_children(MODIFIER_NODE, "SkeletonModifier3D", false, false).size(), 0
	)


func test_only_weapons_with_the_second_grip_elsewhere_need_the_correction(
	weapon: String = use_parameters(OTHER_WEAPONS + CLIP_WEAPONS)
) -> void:
	var glb: Node3D = (load(WeaponHands.WEAPON_PATH % weapon) as PackedScene).instantiate()

	assert_eq(TwoHandGrip.needs_correction(glb), OTHER_WEAPONS.has(weapon), weapon)
	glb.free()


func test_the_grip_key_the_shield_and_the_sheathe_switch_the_heavy_hold() -> void:
	var player: PlayerController = await _two_handed_player("machado")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var inventory: Inventory = player.get_node("Inventory")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_true(hands.is_two_handed(), "two hands")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_process_frames(2)

	assert_false(hands.is_two_handed(), "one hand")

	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_process_frames(2)

	assert_true(hands.is_two_handed(), "two hands again")

	inventory.equip(&"broquel")
	await wait_process_frames(2)

	assert_false(hands.is_two_handed(), "shield in the left hand")

	inventory.unequip(&"broquel")
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_process_frames(2)

	assert_true(hands.is_two_handed(), "two hands without the shield")
	assert_false(grip.is_correcting(), "the axe arm follows the clip")

	hands.set_armed(false)
	await wait_process_frames(2)

	assert_false(hands.is_two_handed(), "sheathed")


## Decisão do dono (15/12): a adaga é curta demais para a segunda mão; a tecla de duas mãos não
## faz nada nela.
func test_the_dagger_stays_in_one_hand() -> void:
	var player: PlayerController = await _two_handed_player("adaga")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_false(hands.is_two_handed(), "the grip key does nothing on the dagger")
	assert_false(grip.is_correcting())
	assert_false(ItemCatalog.allows_two_hands(&"adaga"))
	assert_true(ItemCatalog.allows_two_hands(&"machado"))


## The sheathe key puts the weapon away with the animation and frees its node while the hold is
## still two hands: the arm must let go instead of following a freed weapon.
func test_sheathing_with_the_key_in_two_hands_lets_the_arm_go(
	weapon: String = use_parameters(HEAVY_WEAPONS)
) -> void:
	var player: PlayerController = await _two_handed_player(weapon)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	assert_true(hands.is_two_handed(), "two hands before the sheathe")

	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)
	await wait_seconds(1.5)

	assert_false(hands.is_armed(), "sheathed")
	assert_false(grip.is_correcting(), "no arm modifier on a sheathed weapon")
	assert_null(player.get_node("CharacterModel").skeleton().get_node_or_null(MODIFIER_NODE))


func test_changing_weapon_in_two_hands_follows_the_new_weapon() -> void:
	var player: PlayerController = await _two_handed_player("maca")
	var inventory: Inventory = player.get_node("Inventory")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	inventory.add_item(&"espada_curta", 1)
	inventory.equip(&"espada_curta")
	await wait_process_frames(3)

	assert_false(grip.is_correcting(), "a sword needs no modifier")
	inventory.add_item(&"adaga", 1)

	inventory.equip(&"adaga")
	await wait_process_frames(3)

	assert_false((player.get_node("WeaponHands") as WeaponHands).is_two_handed(), "dagger drops it")
	assert_false(grip.is_correcting())


func _clips_for(weapon: String) -> Array[StringName]:
	var clips: Array[StringName] = []

	clips.append_array(TwoHandClips.TWO_HAND_CLIPS)
	clips.append_array(EXTRA_CLIPS_BY_WEAPON.get(weapon, []))

	return clips


## Devolve Vector2(maior folga da palma, menor alinhamento do +Z da mão com o cabo) ao longo do
## clipe, medidos 1 quadro após cada pose.
func _worst_gap_and_alignment(player: PlayerController, clip: StringName) -> Vector2:
	var model: CharacterModel = player.get_node("CharacterModel")
	var length: float = model.animation_length(clip)
	var widest: float = 0.0
	var lowest_align: float = 1.0

	for moment: float in MOMENTS:
		model.play_animation(clip, 0.0, 0.0, maxf(moment * length, 0.001))
		await wait_process_frames(1)
		widest = maxf(widest, _palm_gap(model))
		lowest_align = minf(lowest_align, _hand_alignment(model))

	return Vector2(widest, lowest_align)


func _widest_spear_gap(player: PlayerController, clip: StringName) -> float:
	var model: CharacterModel = player.get_node("CharacterModel")
	var length: float = model.animation_length(clip)
	var widest: float = 0.0

	for moment: float in MOMENTS:
		model.play_animation(clip, 0.0, 0.0, maxf(moment * length, 0.001))
		await wait_process_frames(1)
		widest = maxf(widest, _off_the_shaft(model))

	return widest


func _palm_gap(model: CharacterModel) -> float:
	var left_hand: Transform3D = _bone_transform(model, LEFT_HAND)
	var palm: Vector3 = left_hand * WeaponHands.OFF_GRIP_OFFSET

	return palm.distance_to(_marker(model, TwoHandGrip.OFF_GRIP_MARKER))


func _hand_alignment(model: CharacterModel) -> float:
	var left_hand: Transform3D = _bone_transform(model, LEFT_HAND)
	var weapon: Node3D = _main_weapon(model)
	var blade: Vector3 = (weapon.global_basis * Vector3.UP).normalized()

	return left_hand.basis.z.normalized().dot(blade)


## Direção para onde o cotovelo esquerdo dobra (no espaço do esqueleto), a partir da pose final.
func _elbow_bend_direction(model: CharacterModel) -> Vector3:
	var skeleton: Skeleton3D = model.skeleton()
	var to_skeleton: Transform3D = skeleton.global_transform.affine_inverse()
	var shoulder: Vector3 = to_skeleton * _bone_transform(model, LEFT_SHOULDER).origin
	var elbow: Vector3 = to_skeleton * _bone_transform(model, LEFT_ELBOW).origin
	var wrist: Vector3 = to_skeleton * _bone_transform(model, LEFT_HAND).origin
	var axis: Vector3 = (wrist - shoulder).normalized()
	var offset: Vector3 = elbow - shoulder

	return (offset - axis * offset.dot(axis)).normalized()


## Do pulso esquerdo à haste (da segunda pegada à base da lâmina).
func _off_the_shaft(model: CharacterModel) -> float:
	var hand: Vector3 = model.hand_point(LEFT_HAND)
	var on_shaft: Vector3 = Geometry3D.get_closest_point_to_segment(
		hand,
		_marker(model, TwoHandGrip.OFF_GRIP_MARKER),
		_marker(model, WeaponHands.BLADE_BASE_MARKER)
	)

	return hand.distance_to(on_shaft)


func _bone_transform(model: CharacterModel, bone: StringName) -> Transform3D:
	var skeleton: Skeleton3D = model.skeleton()
	var anchor_name: String = "TestAnchor_%s" % String(bone)
	var anchor: BoneAttachment3D = skeleton.get_node_or_null(anchor_name) as BoneAttachment3D

	if anchor == null:
		anchor = BoneAttachment3D.new()
		anchor.name = anchor_name
		anchor.bone_name = bone
		skeleton.add_child(anchor)

	return anchor.global_transform


func _main_weapon(model: CharacterModel) -> Node3D:
	var held: Array[Node] = model.skeleton().get_children().filter(_is_main_hand)

	return held[0].get_child(0) as Node3D


func _marker(model: CharacterModel, marker: String) -> Vector3:
	return (_main_weapon(model).find_child(marker, true, false) as Node3D).global_position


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
	var model: CharacterModel

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(2)
	inventory = player.get_node("Inventory")
	hands = player.get_node("WeaponHands")
	model = player.get_node("CharacterModel")
	inventory.unequip(&"broquel")
	inventory.add_item(StringName(weapon), 1)
	inventory.equip(StringName(weapon))
	hands.set_armed(true)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	# Garante âncoras criadas antes das medições de 1 frame.
	_bone_transform(model, LEFT_HAND)
	_bone_transform(model, LEFT_ELBOW)
	_bone_transform(model, LEFT_SHOULDER)
	await wait_process_frames(2)

	return player


## A arma sacada com o LeftArmGrip ligado à mão à força, para medir o modificador numa arma que
## não entra em duas mãos no jogo (os clipes são tocados direto).
func _player_with_forced_grip(weapon: String) -> PlayerController:
	var player: PlayerController = await _two_handed_player(weapon)
	var model: CharacterModel = player.get_node("CharacterModel")
	var grip: TwoHandGrip = player.get_node("TwoHandGrip")

	grip.set_process(false)
	grip.attach(_main_weapon(model))
	await wait_process_frames(2)

	return player


func _press(action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = true

	return event
