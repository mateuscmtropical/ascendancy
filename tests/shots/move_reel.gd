extends Node3D
## The movement of the hero filmed with sound (Movie Maker) on a bare floor with a line every metre,
## as the sample of motion capture he is compared with: by the keys the player has, from the camera
## of the game and from beside. Works on any version of the hero: what a change did is seen side by
## side. The floor is earth (a foot that skids raises dust).

const SETTLE_SECONDS: float = 0.8
const DRAW_SECONDS: float = 1.6
const TAP_SECONDS: float = 0.05
## "second:+action" holds, "-" lets go, "*" taps.
const KEYS: String = (
	"0.3:+move_forward 1.35:-move_forward"
	+ " 2.1:+sprint 2.1:+move_forward 3.2:-move_forward 3.2:+move_back 4.3:-move_back 4.3:-sprint"
	+ " 5.2:+move_forward 6.0:-move_forward 6.0:+move_right 6.8:-move_right 6.8:+move_forward"
	+ " 7.5:*jump 8.6:-move_forward 9.4:*jump"
	+ " 10.4:+walk 10.4:+move_forward 11.8:-move_forward 11.8:-walk"
)
const SECONDS: float = 12.4
const PITCH: float = -0.16
## Of the lens beside him: to the side, up, field of view.
const BESIDE: Vector3 = Vector3(5.4, 1.15, 45.0)

var _arguments: Dictionary[String, String] = {}
var _lens: Camera3D = Camera3D.new()
var _keys: Array[Array] = []
var _seconds: float = -INF
var _is_beside: bool = false

@onready var _player: PlayerController = $Player


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	($Floor as StaticBody3D).set_meta(GroundSurface.META_NAME, GroundSurface.Kind.DIRT)
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	add_child(_lens)
	_run.call_deferred()


func _run() -> void:
	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	for take in _arguments.get("--takes", "back,side").split(","):
		await _film(take)

	get_tree().quit()


func _film(take: String) -> void:
	var yaw: PlayerCamera = _player.get_node(^"CameraYaw")
	var hands: WeaponHands = _player.get_node(^"WeaponHands")
	var first: int

	_seconds = -INF
	_is_beside = take != "back"
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(0.0, 0.0, 4.0)
	(_player.get_node(^"CharacterModel") as Node3D).global_rotation.y = PI
	yaw.global_rotation.y = 0.0
	(yaw.get_node(^"CameraPitch") as Node3D).rotation.x = PITCH
	yaw.rotate_by_mouse(Vector2.ZERO)

	if hands.is_armed() != (take == "armed"):
		_press(&"toggle_weapon", true)
		_press(&"toggle_weapon", false)
		await get_tree().create_timer(DRAW_SECONDS).timeout

	if _is_beside:
		_follow()
		_lens.make_current()
	else:
		_player.make_camera_current()

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	first = Engine.get_process_frames()
	_read_keys(KEYS)
	_seconds = 0.0
	await get_tree().create_timer(SECONDS).timeout
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])


func _read_keys(line: String) -> void:
	_keys.clear()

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

		print("KEY %d %s%s" % [Engine.get_process_frames(), "+" if key[2] else "-", key[1]])
		_press(key[1], key[2])


func _process(_delta: float) -> void:
	if _is_beside:
		_follow()


func _follow() -> void:
	var middle: Vector3 = _player.global_position * Vector3(1.0, 0.0, 1.0)

	_lens.fov = BESIDE.z
	_lens.global_position = middle + Vector3(BESIDE.x, BESIDE.y, 0.0)
	_lens.look_at(middle + Vector3.UP * (BESIDE.y - 0.1))


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
