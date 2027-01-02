extends GutTest
## "A movimentação do tronco está errada ao andar mirando, só as pernas que se movem" (owner,
## 2027-01-02): round a locked enemy the whole man goes to where his legs do (StrideTurn), with
## every weapon, and his free walk and run have the trunk of a man in armour (hero_gait.py). He had
## the hips turned 64 to 110 degrees under a chest that stood still.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## The weapon of each hand; the third: both hands on the first.
const HANDS: Dictionary[String, Array] = {
	"bare": [&"", &""],
	"buckler": [&"espada_curta", &"broquel"],
	"gripped": [&"espada_curta", &"", true],
	"two": [&"espada_curta", &"espada_curta"],
	"great": [&"oathbreaker", &""],
}
const SIDES: Dictionary[StringName, float] = {&"move_left": 1.0, &"move_right": -1.0}
## Degrees: the most the waist is wrung (without the swing of the step), the least the chest goes to
## a side with the legs, the least it swings at each step, and the most it leans going back.
const MOST_WRUNG: float = 50.0
const LEAST_TURNED: float = 28.0
const LEAST_SWING: float = 4.5
const MOST_LEANT_BACKING: float = 9.0
## The chest of the old run swung 38 degrees to either side.
const MOST_SWING: float = 26.0
const SETTLE_FRAMES: int = 60
const WATCHED_FRAMES: int = 90

var _player: PlayerController
var _model: CharacterModel


func after_each() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"walk"]:
		Input.action_release(action)


func test_the_chest_goes_with_the_legs(hands: String = use_parameters(HANDS.keys())) -> void:
	await _spawn(HANDS[hands])

	for is_slow: bool in [true, false]:
		var gait: String = "%s, %s" % [hands, "walking" if is_slow else "running"]
		var ahead: Dictionary = await _walk(&"move_forward", is_slow)

		assert_between(ahead["swing"], LEAST_SWING, MOST_SWING, "%s: the chest swings" % gait)

		for side: StringName in SIDES:
			var seen: Dictionary = await _walk(side, is_slow)
			var turned: float = (seen["chest"] - ahead["chest"]) * SIDES[side]

			# with a great sword on the shoulder his right side is already behind
			if hands != "great" or side == &"move_left":
				assert_gt(turned, LEAST_TURNED, "%s %s: the chest goes too" % [gait, side])

			assert_lt(absf(seen["wrung"]), MOST_WRUNG, "%s %s: at the waist" % [gait, side])


func test_going_back_he_is_upright() -> void:
	await _spawn(HANDS["buckler"])

	assert_gt((await _walk(&"move_forward", false))["lean"], MOST_LEANT_BACKING, "running at it")
	assert_lt(absf((await _walk(&"move_back", false))["lean"]), MOST_LEANT_BACKING, "and from it")


## In degrees, from the front of the body to its left: where the chest looks and how far it swings,
## how much the waist is wrung, and how far the trunk leans ahead.
func _walk(key: StringName, is_slow: bool) -> Dictionary:
	var skeleton: Skeleton3D = _model.skeleton()
	var chest: PackedFloat32Array = []
	var wrung: PackedFloat32Array = []
	var lean: PackedFloat32Array = []

	_player.global_position = Vector3(0.0, 0.05, 0.0)
	_player.velocity = Vector3.ZERO

	if is_slow:
		Input.action_press(&"walk")

	Input.action_press(key)

	for frame in SETTLE_FRAMES + WATCHED_FRAMES:
		_player.lock_facing = Vector3(0.0, 0.0, 200.0) - _player.global_position
		_player.lock_facing.y = 0.0
		await skeleton.skeleton_updated

		if frame >= SETTLE_FRAMES:
			var hips: float = _heading(&"thigh_l", &"thigh_r")
			var trunk: Vector3 = _at(&"neck_01") - _at(&"pelvis")

			chest.append(_heading(&"upperarm_l", &"upperarm_r"))
			wrung.append(chest[-1] - hips)
			lean.append(rad_to_deg(atan2(trunk.z, trunk.y)))

	Input.action_release(key)
	Input.action_release(&"walk")
	await wait_physics_frames(10)

	return {
		"chest": _middle(chest),
		"swing": (_most(chest) + _most(chest, -1.0)) / 2.0,
		"wrung": _middle(wrung),
		"lean": _middle(lean),
	}


func _most(values: PackedFloat32Array, sign_of: float = 1.0) -> float:
	var most: float = -INF

	for value in values:
		most = maxf(most, value * sign_of)

	return most


func _middle(values: PackedFloat32Array) -> float:
	return (_most(values) - _most(values, -1.0)) / 2.0


func _at(bone: StringName) -> Vector3:
	var skeleton: Skeleton3D = _model.skeleton()

	return (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	)


func _heading(left: StringName, right: StringName) -> float:
	var across: Vector3 = _at(left) - _at(right)

	return rad_to_deg(atan2(-across.z, across.x))


func _spawn(held: Array) -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var hands: WeaponHands
	var inventory: Inventory

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = PLAYER_SCENE.instantiate()
	add_child_autoqfree(_player)
	_model = _player.get_node(^"CharacterModel")
	hands = _player.get_node(^"WeaponHands")
	inventory = _player.get_node(^"Inventory")
	(_player.get_node(^"CameraYaw") as Node3D).rotation.y = PI
	_model.rotation.y = 0.0
	hands.set_armed(false)

	for slot: ItemCatalog.Slot in [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND]:
		inventory.unequip(inventory.equipped_in(slot))

	for index in 2:
		if held[index] != &"":
			inventory.add_item(held[index], 1)
			inventory.equip(
				held[index], [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND][index]
			)

	hands.set_armed(held[0] != &"")
	await wait_physics_frames(90)

	if held.size() > 2:
		_tap(WeaponHands.BLOCK_ACTION, true)
		await wait_physics_frames(3)
		_tap(WeaponHands.BLOCK_ACTION, false)
		await wait_physics_frames(40)


func _tap(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
