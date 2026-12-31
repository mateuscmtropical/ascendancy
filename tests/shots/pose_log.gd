extends Node3D
## The poses the game really shows, written to a file without drawing anything: the player on a bare
## floor, by the keys he has, and every bone after the last modifier (trunk, hips, feet on the
## ground) at each frame, for a script to measure (a jump of the pose, the blade against the body,
## the feet against the ground). Runs headless, in seconds.
## Arguments: --out=<file without extension> --seconds=4 --keys="0.5:*attack_punch ..."
## --weapon=espada_curta --shield=broquel (empty: none) --second=<weapon of the left hand>
## --target=<metres ahead of a bandit chief who never strikes, locked>

const TAP_SECONDS: float = 0.05
const SETTLE_SECONDS: float = 1.6

var _arguments: Dictionary[String, String] = {}
var _keys: Array[Array] = []
var _seconds: float = -INF
var _skeleton: Skeleton3D
var _model: CharacterModel
var _fighter: UnarmedFighter
var _file: FileAccess
var _notes: PackedStringArray = []

@onready var _player: PlayerController = $Player


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_run.call_deferred()


func _run() -> void:
	var inventory: Inventory = _player.get_node(^"Inventory")
	var hands: WeaponHands = _player.get_node(^"WeaponHands")
	var weapon: String = _arguments.get("--weapon", "espada_curta")
	var shield: String = _arguments.get("--shield", "broquel")

	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	_model = _player.get_node(^"CharacterModel")
	_fighter = _player.get_node(^"UnarmedFighter")

	for item: StringName in [&"espada_curta", &"broquel"]:
		inventory.unequip(item)

	for item: String in [weapon, shield]:
		if item != "":
			inventory.add_item(StringName(item), 1)
			inventory.equip(StringName(item))

	if _arguments.has("--second"):
		inventory.add_item(StringName(_arguments["--second"]), 1)
		inventory.equip(StringName(_arguments["--second"]), ItemCatalog.Slot.OFF_HAND)

	if weapon != "" or shield != "":
		hands.set_armed(true)

	if _arguments.has("--target"):
		_stand_a_target(_arguments["--target"].to_float())

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	_skeleton = _model.skeleton()
	_file = FileAccess.open(_arguments["--out"] + ".f32", FileAccess.WRITE)
	_skeleton.skeleton_updated.connect(_write)
	_read_keys(_arguments.get("--keys", ""))
	_seconds = 0.0
	await get_tree().create_timer(_arguments.get("--seconds", "4").to_float()).timeout
	_file.close()

	var names: PackedStringArray = []

	for bone in _skeleton.get_bone_count():
		names.append(_skeleton.get_bone_name(bone))

	var head: FileAccess = FileAccess.open(_arguments["--out"] + ".json", FileAccess.WRITE)

	head.store_string(JSON.stringify({"bones": names, "notes": _notes}))
	head.close()
	print("POSES %d frames" % _notes.size())
	get_tree().quit()


func _stand_a_target(away: float) -> void:
	var target: Creature = Creature.new()

	target.species = Creature.Species.BANDIT_CHIEF
	target.position = _player.global_position + _model.global_basis.z.normalized() * away
	target.group = [target]
	target.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child(target)
	target.set_physics_process(false)
	_player.get_node(^"TargetLock").call(
		&"_lock_on", target.find_children("*", "CreatureBody", true, false)[0]
	)


func _write() -> void:
	if not _file.is_open():
		return

	var row: PackedFloat32Array = []

	for bone in _skeleton.get_bone_count():
		var pose: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)
		var turn: Quaternion = pose.basis.orthonormalized().get_rotation_quaternion()

		row.append_array(
			[pose.origin.x, pose.origin.y, pose.origin.z, turn.x, turn.y, turn.z, turn.w]
		)

	_file.store_buffer(row.to_byte_array())
	_notes.append(
		(
			"%.3f %s %s %.3f %.3f %.3f %.3f"
			% [
				_seconds,
				_model.current_animation(),
				(
					FighterMoves.Move.find_key(_fighter.current_move())
					if _fighter.is_attacking()
					else "-"
				),
				_fighter.move_seconds(),
				_player.global_position.x,
				_player.global_position.z,
				_model.animation_seconds()
			]
		)
	)


func _read_keys(line: String) -> void:
	for key in line.split(" ", false):
		var at: float = key.get_slice(":", 0).to_float()
		var how: String = key.get_slice(":", 1).left(1)
		var action: StringName = StringName(key.get_slice(":", 1).substr(1))

		_keys.append([at, action, how != "-"])

		if how == "*":
			_keys.append([at + TAP_SECONDS, action, false])

	_keys.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])


func _physics_process(delta: float) -> void:
	_seconds += delta

	while not _keys.is_empty() and _seconds >= _keys[0][0]:
		var key: Array = _keys.pop_front()
		var event: InputEventAction = InputEventAction.new()

		event.action = key[1]
		event.pressed = key[2]
		Input.parse_input_event(event)
