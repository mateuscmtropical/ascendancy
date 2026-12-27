extends GutTest
## No quadro em que a arma troca de lugar (da cintura ou das costas para a mão, e de volta), ela
## quase não se mexe: a mão já está no cabo, com a lâmina deitada como na bainha, e a mão do escudo
## atrás das costas, debaixo dele. Antes a espada girava 38 graus na troca.
## Medido dentro de skeleton_updated, onde os ossos já levam o gesto da cintura para cima.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## O braço não chega ao cabo no quadril (49 cm de braço, 58 até lá) e a mão não sobe mais pelas
## próprias costas: sobra um palmo curto, mais o que a arma anda num quadro.
const MAX_GAP: float = 0.14
const MAX_TURN_DEGREES: float = 10.0
const TIP_MARKER: String = "blade_tip"

var _skeleton: Skeleton3D
## Por arma (espada ou não): [osso em que está, onde está a pegada, para onde aponta].
var _seen: Dictionary[bool, Array] = {}
## Um por troca de lugar: quanto a pegada andou (m) e quanto a arma girou (graus).
var _jumps: Array[Vector2] = []


func before_each() -> void:
	_seen.clear()
	_jumps.clear()


func after_each() -> void:
	Input.action_release(WeaponHands.GRIP_KEY_ACTION)
	WeaponHands.grip_combo_used = false


func test_the_weapons_barely_move_when_they_change_place_on_the_draw_and_the_sheathe() -> void:
	var hands: WeaponHands = await _watched_hands()

	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)
	await wait_seconds(1.2)
	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)
	await wait_seconds(1.2)

	assert_eq(_jumps.size(), 4, "the sword and the buckler came to the hands and went back")
	_assert_small_jumps()


func test_the_weapons_barely_move_when_the_grip_changes() -> void:
	var hands: WeaponHands = await _watched_hands()

	hands.set_armed(true)
	await wait_physics_frames(2)
	_jumps.clear()
	Input.action_press(WeaponHands.GRIP_KEY_ACTION)
	hands.take_input(_press(&"attack_punch"), true)
	await wait_seconds(1.2)
	hands.take_input(_press(&"attack_punch"), true)
	await wait_seconds(1.2)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_seconds(1.2)
	hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await wait_seconds(1.2)

	assert_eq(
		_jumps.size(), 4, "the buckler went to the back and came, the sword to the hip and came"
	)
	_assert_small_jumps()


func _assert_small_jumps() -> void:
	for jump in _jumps:
		assert_lt(jump.x, MAX_GAP, "the grip is where the hand is")
		assert_lt(jump.y, MAX_TURN_DEGREES, "the weapon lies as it is carried")


func _watched_hands() -> WeaponHands:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_seconds(0.5)
	_skeleton = (player.get_node("CharacterModel") as CharacterModel).skeleton()
	_skeleton.skeleton_updated.connect(_watch_weapons)

	return player.get_node("WeaponHands")


func _watch_weapons() -> void:
	for holder: BoneAttachment3D in _skeleton.get_children().filter(_holds_a_weapon):
		_watch(holder)


func _holds_a_weapon(child: Node) -> bool:
	var is_holder: bool = child is BoneAttachment3D and not child.is_queued_for_deletion()

	return is_holder and child.find_child(WeaponHands.GRIP_MARKER, true, false) != null


func _watch(holder: BoneAttachment3D) -> void:
	var weapon: Node3D = WeaponMounts.weapon_of(holder)
	var is_sword: bool = weapon.find_child(TIP_MARKER, true, false) != null
	var bone: Transform3D = _skeleton.get_bone_global_pose(_skeleton.find_bone(holder.bone_name))
	var placed: Transform3D = _skeleton.global_transform * bone * weapon.transform
	var grip: Vector3 = (
		placed * (weapon.find_child(WeaponHands.GRIP_MARKER, true, false) as Node3D).position
	)
	var axis: Vector3 = placed.basis.orthonormalized() * (Vector3.UP if is_sword else Vector3.BACK)
	var before: Array = _seen.get(is_sword, [holder.bone_name, grip, axis])

	if before[0] != holder.bone_name:
		_jumps.append(Vector2(grip.distance_to(before[1]), rad_to_deg(axis.angle_to(before[2]))))

	_seen[is_sword] = [holder.bone_name, grip, axis]


func _press(action: StringName) -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true

	return press
