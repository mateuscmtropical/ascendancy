extends Node
## Measures, in the running game, how far each weapon jumps when a draw or a sheathe moves it
## between the body and the hand: per frame the grip marker and the weapon's axes in the model's
## frame; at the frame its bone changes, the difference from the frame before. Run headless with
## --fixed-fps 60 from the project folder.

const PLAYER_SCENE: String = "res://features/player/player.tscn"
const SETTLE_FRAMES: int = 30
const GESTURE_FRAMES: int = 75

var _player: PlayerController
var _hands: WeaponHands
var _model: CharacterModel
var _frame: int = 0
var _last: Dictionary = {}
var _phase: String = "draw"
## Frames still to report after each weapon's hand-over.
var _after: Dictionary = {}


func _ready() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	add_child(_player)
	_hands = _player.get_node("WeaponHands") as WeaponHands
	_model = _player.get_node("CharacterModel") as CharacterModel


func _process(_delta: float) -> void:
	_frame += 1

	if _frame == SETTLE_FRAMES:
		_toggle()

	if _frame == SETTLE_FRAMES + GESTURE_FRAMES:
		_phase = "sheathe"
		_toggle()

	if _frame >= SETTLE_FRAMES:
		_compare(_weapons())

	if _frame > SETTLE_FRAMES + 2 * GESTURE_FRAMES:
		get_tree().quit()


func _toggle() -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = WeaponHands.TOGGLE_ACTION
	press.pressed = true
	_hands.take_input(press, true)


func _weapons() -> Dictionary:
	var found: Dictionary = {}

	for holder in _model.skeleton().get_children():
		if not holder is BoneAttachment3D:
			continue

		if holder.get_child_count() == 0:
			continue

		var weapon: Node3D = WeaponMounts.weapon_of(holder)
		var grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)

		if grip == null:
			continue

		var kind: String = (
			"sword" if weapon.find_child(WeaponHands.BLADE_TIP_MARKER, true, false) else "buckler"
		)
		var placed: Transform3D = _model.global_transform.affine_inverse() * weapon.global_transform

		placed.origin = _model.global_transform.affine_inverse() * grip.global_position

		found[kind] = [holder.bone_name, placed]

	return found


func _compare(now: Dictionary) -> void:
	for kind in now:
		if _last.has(kind) and _last[kind][0] != now[kind][0]:
			var before: Transform3D = _last[kind][1]
			var after: Transform3D = now[kind][1]
			print(
				(
					"JUMP %s %s frame %d: %s -> %s, grip %.1f cm, long axis %.0f deg, flat %.0f deg"
					% [
						_phase,
						kind,
						_frame,
						_last[kind][0],
						now[kind][0],
						before.origin.distance_to(after.origin) * 100.0,
						rad_to_deg((before.basis * Vector3.UP).angle_to(after.basis * Vector3.UP)),
						rad_to_deg(
							(before.basis * Vector3.BACK).angle_to(after.basis * Vector3.BACK)
						),
					]
				)
			)
			_after[kind] = 12
		elif _after.get(kind, 0) > 0 and _last.has(kind):
			_after[kind] -= 1
			print(
				(
					"STEP %s %s frame %d: turned %.1f deg, moved %.1f cm"
					% [
						_phase,
						kind,
						_frame,
						rad_to_deg(
							Quaternion(_last[kind][1].basis.orthonormalized()).angle_to(
								Quaternion(now[kind][1].basis.orthonormalized())
							)
						),
						_last[kind][1].origin.distance_to(now[kind][1].origin) * 100.0,
					]
				)
			)

	_last = now
	_note_pelvis()


## At the frames of the switches, where the pelvis is (in the model's frame, against its rest)
## and what the body plays.
func _note_pelvis() -> void:
	if _frame != SETTLE_FRAMES + 18 and _frame != SETTLE_FRAMES + GESTURE_FRAMES + 28:
		return

	var skeleton: Skeleton3D = _model.skeleton()
	var bone: int = skeleton.find_bone("pelvis")
	var to_model: Transform3D = _model.global_transform.affine_inverse() * skeleton.global_transform
	var now: Transform3D = to_model * skeleton.get_bone_global_pose(bone)
	var rest: Transform3D = to_model * skeleton.get_bone_global_rest(bone)
	var turn: Vector3 = (now.basis * rest.basis.inverse()).get_euler() * 180.0 / PI

	print(
		"PELVIS %s frame %d: offset %s turn %s" % [_phase, _frame, now.origin - rest.origin, turn]
	)
