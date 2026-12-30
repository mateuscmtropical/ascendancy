extends Node3D
## Temporary: dumps the real pose of the hero frame by frame (no drawing needed).
const NAMES: Array[String] = ["pelvis","spine_01","spine_02","spine_03","neck_01","Head","clavicle_l","upperarm_l","lowerarm_l","hand_l","clavicle_r","upperarm_r","lowerarm_r","hand_r","thigh_l","calf_l","foot_l","ball_l","thigh_r","calf_r","foot_r","ball_r"]
var _keys: Array = []
var _s: float = -INF
var _out: FileAccess
var _until: float = 0.0
@onready var _player: PlayerController = $Player
@onready var _model: CharacterModel = $Player/CharacterModel

func _ready() -> void:
	var a: Dictionary = {}
	for one in OS.get_cmdline_user_args():
		a[one.get_slice("=", 0)] = one.substr(one.find("=") + 1)
	_out = FileAccess.open(a["--out"], FileAccess.WRITE)
	_until = a["--until"].to_float()
	for key: String in a["--keys"].split(" ", false):
		var how: String = key.get_slice(":", 1).left(1)
		var act: String = key.get_slice(":", 1).substr(1)
		_keys.append([key.to_float(), act, how != "-"])
		if how == "*": _keys.append([key.to_float() + 0.05, act, false])
	_keys.sort_custom(func(x, y): return x[0] < y[0])
	await get_tree().create_timer(1.0).timeout
	_model.global_basis = Basis.IDENTITY.rotated(Vector3.UP, PI)
	if a.has("--armed"):
		_press("toggle_weapon", true); _press("toggle_weapon", false)
		await get_tree().create_timer(1.6).timeout
	_model.posed.connect(_dump)
	_s = 0.0

func _physics_process(delta: float) -> void:
	_s += delta
	while not _keys.is_empty() and _s >= _keys[0][0]:
		var k: Array = _keys.pop_front()
		_press(k[1], k[2])
	if _s > _until:
		_out.close()
		get_tree().quit()

func _dump() -> void:
	if _s < 0.0: return
	var sk: Skeleton3D = _model.skeleton()
	var row: Dictionary = {"t": _s, "v": [_player.velocity.x, _player.velocity.y, _player.velocity.z], "p": [_player.global_position.x, _player.global_position.y, _player.global_position.z], "yaw": _model.global_rotation.y, "clip": String(_model.current_animation()), "st": int(_player._stance), "b": {}}
	for n in NAMES:
		var o: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n))).origin
		row["b"][n] = [snappedf(o.x, 0.001), snappedf(o.y, 0.001), snappedf(o.z, 0.001)]
	_out.store_line(JSON.stringify(row))

func _press(action: String, on: bool) -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = on
	Input.parse_input_event(e)
