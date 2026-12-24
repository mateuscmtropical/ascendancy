extends GutTest
## A espada das costas (WeaponMounts.BACK_WEAPONS) é sacada e guardada por cima do ombro direito
## (dono, 22/12: "a animação dele equipando e desequipando a espada está na cintura, mesmo ele
## colocando nas costas"): no instante da troca a mão está atrás do ombro e no cabo, em todo corpo,
## parado e andando, com o broquel e com a capa por baixo. As armas da cintura seguem como eram.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const FEMALE_BODY: PackedScene = preload("res://art/characters/adventurer_female.gltf")
## O relógio do teste põe a troca até meio quadro antes ou depois da pegada, com a mão andando.
## A andar, o passo em que o gesto cai muda a folga: de 1,8 a 4,3 cm.
const HAND_OVER_TOLERANCE: float = 0.05
const MAX_SWITCH_FRAMES: int = 150
## [com broquel, com capa, andando, corpo feminino]
const CASES: Array = [
	[true, false, false, false],
	[false, false, false, false],
	[true, true, false, false],
	[false, true, false, false],
	[true, false, true, false],
	[true, true, true, false],
	[true, true, false, true],
	[false, false, false, true],
]

var _player: PlayerController
var _hands: WeaponHands
var _model: CharacterModel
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
	_model = _player.get_node("CharacterModel")
	_inventory = _player.get_node("Inventory")
	await wait_physics_frames(5)


func after_each() -> void:
	Input.action_release(&"move_forward")


func test_the_hand_takes_and_leaves_the_sword_where_it_hangs(
	given: Array = use_parameters(CASES)
) -> void:
	await _dress(given[0], given[1], given[3])

	if given[2]:
		Input.action_press(&"move_forward")
		await wait_seconds(1.0)

	await _switch_until_armed_is(true)
	_assert_on_the_hilt("draw %s" % [given])
	await wait_seconds(1.5)
	await _switch_until_armed_is(false)
	_assert_on_the_hilt("sheathe %s" % [given])


func test_changing_the_grip_goes_over_the_shoulder_too() -> void:
	await _dress(true, false, false)
	await _switch_until_armed_is(true)
	await wait_seconds(1.5)
	_hands.call("_set_grip", false, true)
	await _wait_for_the_hand_over()
	_assert_on_the_hilt("both hands on the shield")
	await wait_seconds(1.5)
	_hands.call("_set_grip", false, false)
	await _wait_for_the_hand_over()
	_assert_on_the_hilt("back to the sword")


func test_the_belt_weapons_keep_their_clips() -> void:
	var gear: HandGear = HandGear.new()

	for clip: StringName in BackPoses.GESTURES:
		assert_eq(BackPoses.gesture(clip, gear, _model.skeleton()), clip)
		assert_eq(BackPoses.grab_seconds(clip, gear, 0.3), 0.3)

	assert_eq(BackPoses.move_clips(WeaponPoses.Hold.TWO_HAND, "espada_longa"), {})


func test_every_clip_is_baked() -> void:
	for clip in BackPoses.every_clip():
		assert_true(_model._animation_player.has_animation(clip), clip)


func _dress(has_shield: bool, has_cape: bool, is_female: bool) -> void:
	if is_female:
		_player.set_appearance(FEMALE_BODY, Color.BROWN)

	_equip(&"oathbreaker")

	for piece in BossPrizes.KNIGHT_SET if has_cape else []:
		_equip(piece)

	if not has_shield:
		_inventory.unequip(_inventory.equipped_in(ItemCatalog.Slot.OFF_HAND))

	await wait_seconds(0.5)


func _equip(item: StringName) -> void:
	_inventory.add_item(item, 1)
	_inventory.equip(item)


func _switch_until_armed_is(armed: bool) -> void:
	_hands.toggle_drawn()
	await _wait_for_the_hand_over()
	assert_eq(_hands.is_armed(), armed)


## Para no quadro da troca, antes de a arma escorregar para o lugar novo.
func _wait_for_the_hand_over() -> void:
	for frame in MAX_SWITCH_FRAMES:
		await wait_process_frames(1)

		if not _hands._switch.is_reaching():
			return

	fail_test("the hand never took the sword")


func _assert_on_the_hilt(gesture: String) -> void:
	var swords: Array = _hands._carried._settling.filter(
		func(entry: Array) -> bool:
			return entry[0].find_child(WeaponHands.BLADE_TIP_MARKER, true, false) != null
	)
	var gap: float

	assert_eq(swords.size(), 1, "%s: the sword changes place" % gesture)

	if swords.is_empty():
		return

	gap = _gap_of(swords[0])
	gut.p("BACK %s: hand %.1f cm from the hilt" % [gesture, gap * 100.0])
	assert_lt(gap, HAND_OVER_TOLERANCE, "%s: %.1f cm" % [gesture, gap * 100.0])
	assert_gt(_hand_over_shoulder(), 0.0, "%s: the hand is above the shoulder" % gesture)


## Da pegada onde ela estava até onde o lugar novo a põe.
func _gap_of(entry: Array) -> float:
	var grip: Vector3 = entry[0].find_child(WeaponHands.GRIP_MARKER, true, false).position

	return ((entry[1] as Transform3D) * grip).distance_to((entry[2] as Transform3D) * grip)


## Quanto o punho está acima do ombro direito (m): na cintura, abaixo.
func _hand_over_shoulder() -> float:
	var skeleton: Skeleton3D = _model.skeleton()
	var hand: Vector3 = _hands._carried._anchor(WeaponHands.MAIN_BONE).global_position
	var shoulder: int = skeleton.find_bone("upperarm_r")

	return hand.y - (skeleton.global_transform * skeleton.get_bone_global_pose(shoulder)).origin.y
