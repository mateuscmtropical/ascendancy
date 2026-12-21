extends GutTest
## Clava, machado e maça em duas mãos no jogador de verdade (A22): a pegada escolhe os clipes
## pesados do ombro em toda troca, e no combo um golpe pesado entra no seguinte sem salto maior
## que o dos cortes de espada de duas mãos (Great_*) que eles substituem.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEAVY_WEAPONS: Array[String] = ["clava", "machado", "maca"]
const LEFT_HAND: StringName = &"hand_l"
const RIGHT_HAND: StringName = &"hand_r"
## Folga sobre a costura da espada: o pesado pode saltar até isto a mais (número do Claude).
const SEAM_SLACK: float = 0.05
## Pares de golpes que encadeiam nas correntes CLUB e SMASH (FighterMoves.GREAT_CHAIN_BY_MOVESET).
const HEAVY_SEAMS: Array[Array] = [
	[FighterMoves.Move.GREAT_DIAGONAL, FighterMoves.Move.GREAT_HORIZONTAL],
	[FighterMoves.Move.GREAT_CHOP, FighterMoves.Move.GREAT_SMASH_SIDE],
	[FighterMoves.Move.GREAT_SMASH, FighterMoves.Move.GREAT_SMASH_SIDE],
	[FighterMoves.Move.GREAT_SMASH_SIDE, FighterMoves.Move.GREAT_RISING],
	[FighterMoves.Move.GREAT_RISING, FighterMoves.Move.GREAT_CHOP_HIGH],
	[FighterMoves.Move.GREAT_HORIZONTAL, FighterMoves.Move.GREAT_CHOP],
]


func test_the_two_handed_grip_takes_the_heavy_clips(
	weapon: String = use_parameters(HEAVY_WEAPONS)
) -> void:
	var player: PlayerController = await _player_with(weapon)
	var hands: WeaponHands = player.get_node("WeaponHands")

	await _grip_two_hands(hands)
	_assert_heavy(player, weapon)


## Trocar para a espada longa volta aos clipes de espada; voltar à arma pesada volta ao ombro.
func test_every_weapon_swap_picks_the_clips_of_the_weapon_in_hand() -> void:
	var player: PlayerController = await _player_with("clava")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	await _grip_two_hands(hands)
	await _equip(player, "espada_longa")
	await _grip_two_hands(hands)
	assert_eq(hands.clip_for(&"combat/Fight_Idle"), &"melee/Sword_Idle_2H")
	assert_eq(fighter.animation_of(FighterMoves.Move.GREAT_DIAGONAL), &"melee/Great_Diagonal")

	await _equip(player, "maca")
	assert_false(hands.is_two_handed(), "swapping goes back to one hand")
	await _grip_two_hands(hands)
	_assert_heavy(player, "maca")

	hands.set_armed(false)
	await wait_process_frames(2)
	assert_eq(hands.clip_for(&"ual1/Walk"), &"ual1/Walk", "sheathed walks bare")


func test_a_heavy_combo_seam_jumps_no_more_than_the_sword_one() -> void:
	var poser: MeleePoser = MeleePoser.new()

	add_child_autofree(poser)

	for seam in HEAVY_SEAMS:
		var heavy: float = _seam_jump(
			poser,
			WeaponStyles.HEAVY_MOVE_CLIPS[seam[0]],
			WeaponStyles.HEAVY_MOVE_CLIPS[seam[1]],
			seam[0]
		)
		var sword: float = _seam_jump(
			poser,
			FighterMoves.ANIMATION_BY_MOVE[seam[0]],
			FighterMoves.ANIMATION_BY_MOVE[seam[1]],
			seam[0]
		)

		var names: String = (
			"%s -> %s" % [FighterMoves.Move.find_key(seam[0]), FighterMoves.Move.find_key(seam[1])]
		)

		gut.p("seam %s: heavy %.3f m, sword %.3f m" % [names, heavy, sword])
		assert_lt(heavy, sword + SEAM_SLACK, "heavy seam %s" % names)


## O quanto as mãos saltam do instante em que o golpe aceita o próximo até o começo dele.
func _seam_jump(
	poser: MeleePoser, from_clip: StringName, to_clip: StringName, from_move: FighterMoves.Move
) -> float:
	var hands_out: Array[Vector3] = []
	var jump: float = 0.0

	poser.pose(from_clip, FighterMoves.CHAIN_SECONDS_BY_MOVE[from_move])
	hands_out = [poser.bone_origin(LEFT_HAND), poser.bone_origin(RIGHT_HAND)]
	poser.pose(to_clip, 0.0)
	jump = maxf(
		hands_out[0].distance_to(poser.bone_origin(LEFT_HAND)),
		hands_out[1].distance_to(poser.bone_origin(RIGHT_HAND))
	)

	return jump


func _assert_heavy(player: PlayerController, weapon: String) -> void:
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	assert_true(hands.is_two_handed(), "%s in two hands" % weapon)

	for stance: StringName in WeaponStyles.HEAVY_STANCE_CLIPS:
		assert_eq(
			hands.clip_for(stance),
			WeaponStyles.HEAVY_STANCE_CLIPS[stance],
			"%s %s" % [weapon, stance]
		)

	for move: FighterMoves.Move in WeaponStyles.HEAVY_MOVE_CLIPS:
		assert_eq(
			fighter.animation_of(move),
			WeaponStyles.HEAVY_MOVE_CLIPS[move],
			"%s %s" % [weapon, move]
		)


func _player_with(weapon: String) -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(2)
	player.get_node("Inventory").unequip(&"broquel")
	await _equip(player, weapon)
	player.get_node("WeaponHands").set_armed(true)
	await wait_process_frames(2)

	return player


func _equip(player: PlayerController, weapon: String) -> void:
	var inventory: Inventory = player.get_node("Inventory")

	inventory.add_item(StringName(weapon), 1)
	inventory.equip(StringName(weapon))
	await wait_process_frames(2)


func _grip_two_hands(hands: WeaponHands) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = WeaponHands.BLOCK_ACTION
	event.pressed = true
	hands.take_input(event, true)
	await wait_process_frames(2)
