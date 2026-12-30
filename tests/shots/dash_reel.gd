extends Node3D
## The hero's dash filmed with sound (Movie Maker) in the hall of the forsworn knight, by the same
## keys the player has: once for each take, always from the same spot. Works on any version of the
## dodge: what a change did to it is seen side by side.
## Arguments: --takes=back,side,stop,fight (back: the camera of the game, he dashes from standing
## and sprints on; side: the same seen from beside; stop: nothing asked, seen from beside; fight:
## sword in hand, the camera of the game, cuts and dashes tied together).
## Only the keep is raised, under the sky and the graphics of the game, and nothing is drawn between
## the takes. Prints "CUES take first_frame last_frame" and "MARK dash frame".

const OWNER_GRAPHICS: Dictionary = preload("res://tests/shots/action_bench.gd").OWNER_GRAPHICS
const TIME_OF_DAY: float = 0.18
const HERO_SPOT: Vector3 = Vector3(156, 0, 298)
## From the middle of the hall, against the way he goes.
const STARTS_AT: float = 9.0
const SETTLE_SECONDS: float = 1.2
const LIGHT_SETTLES_SECONDS: float = 0.5
const DRAW_SECONDS: float = 1.3
const TAP_SECONDS: float = 0.05
## Keys of each take: "second:+action" holds, "-" lets go, "*" taps.
const KEYS: Dictionary[String, String] = {
	"back": "0.5:+move_forward 0.5:+sprint 0.5:*dodge 1.75:*dodge 2.6:-move_forward 2.6:-sprint",
	"side": "0.5:+move_forward 0.5:+sprint 0.5:*dodge 1.5:-move_forward 1.5:-sprint",
	"stop": "0.5:*dodge",
	"fight":
	(
		"0.4:*attack_punch 0.95:*attack_punch 1.4:+move_right 1.45:*dodge 1.75:-move_right"
		+ " 1.78:*attack_punch 2.5:+move_forward 2.5:+move_left 2.55:*dodge 2.9:*attack_punch"
		+ " 2.95:-move_forward 2.95:-move_left"
	),
}
const SECONDS: Dictionary[String, float] = {"back": 3.1, "side": 1.9, "stop": 1.7, "fight": 3.65}
## Of the lens beside him: to the side, up, field of view; and how fast it goes after him.
const BESIDE: Vector3 = Vector3(6.2, 1.25, 50.0)
const BESIDE_PACE: float = 3.4
const PITCH: float = -0.16

var _arguments: Dictionary[String, String] = {}
var _lens: Camera3D = Camera3D.new()
var _middle: Vector3
var _way: Vector3
var _keys: Array[Array] = []
var _seconds: float = -INF
var _is_beside: bool = false

@onready var _player: PlayerController = $Player


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	for setting: GameSettings.Setting in OWNER_GRAPHICS:
		GameSettings.choose(setting, OWNER_GRAPHICS[setting])

	get_viewport().disable_3d = true
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	add_child(_lens)
	(_player.get_node(^"PlayerDodge") as PlayerDodge).rolled.connect(
		func() -> void: print("MARK dash %d" % Engine.get_process_frames())
	)
	_raise_keep()
	_run.call_deferred()


func _raise_keep() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))
	var day: DayNightCycle = $DayNight
	var keep: Dungeon = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == &"boss_2")]
	)

	add_child(keep)
	keep.follow_sky(day)
	day.time_scale = 0.0
	day.set_time_of_day(TIME_OF_DAY)
	add_child(WorldCompositor.new($WorldEnvironment, $Sun))

	# the hall is his alone: its master only says where the middle is
	var boss: Boss = keep.station_boss(_player).boss

	_middle = boss.room.middle
	_way = (_middle - keep.to_global(HERO_SPOT)).normalized() * Vector3(1.0, 0.0, 1.0)
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	boss.visible = false


func _run() -> void:
	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	for take in _arguments.get("--takes", "back,side,stop,fight").split(","):
		await _film(take)

	get_tree().quit()


func _film(take: String) -> void:
	var yaw: PlayerCamera = _player.get_node(^"CameraYaw")
	var hands: WeaponHands = _player.get_node(^"WeaponHands")
	var first: int

	_clear_the_hall()
	_seconds = -INF
	_is_beside = take == "side" or take == "stop"
	_player.velocity = Vector3.ZERO
	_player.global_position = _middle - _way * STARTS_AT
	(_player.get_node(^"CharacterModel") as Node3D).global_rotation.y = atan2(_way.x, _way.z)
	yaw.global_rotation.y = atan2(-_way.x, -_way.z)
	yaw.rotate_by_mouse(Vector2.ZERO)
	(yaw.get_node(^"CameraPitch") as Node3D).rotation.x = PITCH
	yaw.rotate_by_mouse(Vector2.ZERO)

	if hands.is_armed() != (take == "fight"):
		_press(&"toggle_weapon", true)
		_press(&"toggle_weapon", false)
		await get_tree().create_timer(DRAW_SECONDS).timeout

	if _is_beside:
		_look_from_beside(1.0)
		_lens.make_current()
	else:
		_player.make_camera_current()

	await get_tree().create_timer(SETTLE_SECONDS - LIGHT_SETTLES_SECONDS).timeout
	get_viewport().disable_3d = false
	await get_tree().create_timer(LIGHT_SETTLES_SECONDS).timeout
	_clear_the_hall()
	first = Engine.get_process_frames()
	_read_keys(KEYS[take])
	_seconds = 0.0
	await get_tree().create_timer(SECONDS[take]).timeout
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
	get_viewport().disable_3d = true


## The guard of the keep and its master, that wakes by himself, come for him otherwise.
func _clear_the_hall() -> void:
	for creature: Creature in find_children("*", "Creature", true, false):
		creature.process_mode = Node.PROCESS_MODE_DISABLED
		creature.visible = false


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
	# one that wakes by itself (they sleep by distance) would hit him in the middle of a take
	_clear_the_hall()

	while not _keys.is_empty() and _seconds >= _keys[0][0]:
		var key: Array = _keys.pop_front()

		_press(key[1], key[2])


func _process(delta: float) -> void:
	if _is_beside:
		_look_from_beside(1.0 - exp(-BESIDE_PACE * delta))


func _look_from_beside(share: float) -> void:
	var side: Vector3 = _way.cross(Vector3.UP)
	var spot: Vector3 = _player.global_position + _way * 1.6 + side * BESIDE.x

	_lens.fov = BESIDE.z
	_lens.global_position = _lens.global_position.lerp(spot + Vector3.UP * BESIDE.y, share)
	_lens.look_at(_lens.global_position - side * BESIDE.x + Vector3.DOWN * 0.3)


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
