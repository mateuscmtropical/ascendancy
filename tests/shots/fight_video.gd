extends Node3D
## The fights as they are, for the owner to watch: in the real world (the hub scene), the hero's
## combos standing, walking, and running, then the creatures and bosses that fight
## him. Everything goes through the game's own keys. Record with --write-movie and --fixed-fps 60;
## each take prints CUT <first frame> <last frame> <name>, and tools cut the loading out.
## Arguments after --: --at=<x,z> --yaw=<degrees he runs to> [--takes=<name,name>] [--time=<0 a 1>].

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SETTLE_LIMIT: int = 180000
const TAP_SECONDS: float = 0.05
const CAMERA_FOLLOW: float = 7.0
## Fighters this near (m) fit the view of the take as it is.
const NEAR_FIGHT: float = 3.0
## A boss gets up before he fights: the take starts when he is almost up.
const BOSS_RISES: float = 1.8
const LOOK_HEIGHT: float = 0.95
## name, caption, seconds, keys "at:+action" (+ holds, - lets go, * taps), camera (side, height,
## ahead of the hero), and for the fights: foe or boss, metres away.
const TAKES: Array[Dictionary] = [
	{
		"name": "still",
		"caption": "Herói parado: combo inteiro",
		"seconds": 4.6,
		"camera": Vector3(3.0, 1.35, 2.6),
		"keys":
		"0.5:*attack_punch 0.85:*attack_punch 1.3:*attack_punch 1.8:*attack_punch 2.3:*attack_punch",
	},
	{
		"name": "pause",
		"caption": "Parado, com uma pausa no meio (outro ramo do combo)",
		"seconds": 5.0,
		"camera": Vector3(4.2, 1.2, 0.3),
		"keys":
		"0.5:*attack_punch 0.85:*attack_punch 2.05:*attack_punch 2.5:*attack_punch 3.0:*attack_punch",
	},
	{
		"name": "walk",
		"caption": "Andando",
		"seconds": 5.4,
		"camera": Vector3(4.4, 1.3, 0.8),
		"keys":
		(
			"0.1:+walk 0.1:+move_forward 1.6:*attack_punch 2.0:*attack_punch 2.5:*attack_punch"
			+ " 3.0:*attack_punch 4.8:-move_forward 4.8:-walk"
		),
	},
	{
		"name": "run",
		"caption": "Correndo",
		"seconds": 5.4,
		"camera": Vector3(4.6, 1.3, 0.8),
		"keys":
		(
			"0.1:+move_forward 1.3:*attack_punch 1.65:*attack_punch 2.1:*attack_punch"
			+ " 2.6:*attack_punch 4.4:-move_forward"
		),
	},
	{
		"name": "turn",
		"caption": "Corre, freia e volta",
		"seconds": 4.4,
		"camera": Vector3(4.8, 1.3, 0.0),
		"keys": "0.1:+move_forward 1.6:-move_forward 1.6:+move_back 3.2:-move_back",
	},
	{
		"name": "lock",
		"caption": "Travado no inimigo: rodeia e corta",
		"seconds": 5.6,
		"camera": Vector3(5.0, 1.6, 1.0),
		"fov": 48.0,
		"foe": "living_armor",
		"is_tame": true,
		"away": 3.2,
		"keys":
		(
			"0.3:+move_right 0.95:-move_right 1.0:+move_left 1.65:-move_left 2.0:+move_forward"
			+ " 2.35:-move_forward 2.4:*attack_punch 2.8:*attack_punch 3.25:*attack_punch"
			+ " 3.75:*attack_punch"
		),
	},
	{
		"name": "bandit",
		"caption": "Bandido",
		"seconds": 9.0,
		"camera": Vector3(4.6, 1.4, 1.6),
		"foe": "bandit",
		"away": 4.0,
		"keys": "6.0:*attack_punch 6.4:*attack_punch 6.9:*attack_punch 7.4:*attack_punch",
	},
	{
		"name": "armor",
		"caption": "Armadura viva",
		"seconds": 8.0,
		"camera": Vector3(4.6, 1.4, 1.6),
		"foe": "living_armor",
		"away": 4.0,
		"keys": "",
	},
	{
		"name": "goblin",
		"caption": "Goblin",
		"seconds": 8.0,
		"camera": Vector3(4.4, 1.3, 1.5),
		"foe": "goblin",
		"away": 4.0,
		"keys": "5.5:*attack_punch 5.9:*attack_punch 6.4:*attack_punch",
	},
	{
		"name": "thresher",
		"caption": "Espantalho",
		"seconds": 7.0,
		"camera": Vector3(4.6, 1.4, 1.6),
		"foe": "thresher",
		"away": 4.0,
		"keys": "",
	},
	{
		"name": "slime",
		"caption": "Slime grande",
		"seconds": 8.0,
		"camera": Vector3(5.4, 1.9, 1.6),
		"fov": 56.0,
		"foe": "slime_brute",
		"away": 4.5,
		"keys": "",
	},
	{
		"name": "captain",
		"caption": "Capitão dos bandidos (chefe)",
		"seconds": 10.0,
		"camera": Vector3(4.6, 1.4, 1.4),
		"boss": "mini_east",
		"away": 4.5,
		"keys": "",
	},
	{
		"name": "knight",
		"caption": "Aldric, o cavaleiro (chefe)",
		"seconds": 10.0,
		"camera": Vector3(4.8, 1.5, 1.4),
		"boss": "boss_2",
		"away": 4.5,
		"keys": "",
	},
	{
		"name": "king",
		"caption": "Grashnak, o rei goblin (chefe)",
		"seconds": 11.0,
		"camera": Vector3(5.4, 2.2, 1.4),
		"fov": 62.0,
		"boss": "floor_boss",
		"away": 4.0,
		"keys": "",
	},
]

var _take: Dictionary = {}
var _seconds: float = 0.0
var _keys: Array[Array] = []
var _foe: Creature
var _focus: Vector3
var _yaw: float = 0.0
## How much further back the camera stands, the fighters being apart.
var _width: float = 1.0
var _widest: float = 1.2
var _spot: Vector3
## Where the camera looks between the hero (0) and the foe (1).
var _foe_share: float = 0.5
var _caption: Label = Label.new()

@onready var _hub: Hub = $Hub
@onready var _camera: Camera3D = $Camera
@onready var _player: PlayerController = $Hub/Player
@onready var _terrain: WildsTerrain = ($Hub/WildsStreamer as WildsStreamer).terrain


func _ready() -> void:
	var day_night: DayNightCycle = $Hub/DayNight
	var screen: CanvasLayer = CanvasLayer.new()

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_hub.show_scenery()
	_hub.set_time_of_day(_argument("--time=", "0.2").to_float())
	day_night.time_scale = 0.0

	for layer in _player.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()

	_caption.position = Vector2(28.0, 20.0)
	_caption.add_theme_font_size_override(&"font_size", 28)
	_caption.add_theme_constant_override(&"outline_size", 8)
	_caption.add_theme_color_override(&"font_outline_color", Color(0.17, 0.13, 0.21))
	add_child(screen)
	screen.add_child(_caption)
	_camera.far = OpenWorld.CAMERA_FAR
	_camera.make_current()
	_run.call_deferred()


func _process(delta: float) -> void:
	var middle: Vector3

	if _take.is_empty():
		return

	_seconds += delta
	middle = _player.global_position

	if _foe != null and is_instance_valid(_foe):
		middle = middle.lerp(_foe.global_position, _foe_share)
		_foe.vitals.refill()

	(_player.get_node(^"PlayerCombat") as PlayerCombat).vitals.refill()
	_focus = _focus.lerp(middle, 1.0 - exp(-CAMERA_FOLLOW * delta))
	_place_camera()

	while not _keys.is_empty() and _seconds >= _keys[0][0]:
		var key: Array = _keys.pop_front()

		_press(key[1], key[2])


func _run() -> void:
	var at: PackedFloat64Array = _argument("--at=", "0,0").split_floats(",")
	var wanted: PackedStringArray = _argument("--takes=", "").split(",", false)
	var deadline: int = Time.get_ticks_msec() + SETTLE_LIMIT

	_yaw = deg_to_rad(_argument("--yaw=", "0").to_float())
	_spot = Vector3(at[0], _terrain.height_at(at[0], at[1]) + 0.1, at[1])
	_player.global_position = _spot
	await get_tree().process_frame

	while not _hub.is_settled() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

	_hub._is_playing = true
	# The town is only the stage: its law (nobody fights inside) is lifted for the film.
	(_player.get_node(^"PlayerCombat") as PlayerCombat).towns.clear()
	_player.is_input_enabled = true

	# Nobody walks between the camera and the fight.
	for person in (
		get_tree().get_nodes_in_group(WalkingNpc.GROUP)
		+ get_tree().get_nodes_in_group(Carriage.GROUP)
	):
		(person as Node3D).hide()
		(person as Node3D).process_mode = Node.PROCESS_MODE_DISABLED

	await _wait(1.0)
	_press(&"toggle_weapon", true)
	_press(&"toggle_weapon", false)
	await _wait(1.2)

	await _run_takes(wanted)
	get_tree().quit()


func _run_takes(wanted: PackedStringArray) -> void:
	for take in TAKES:
		if wanted.is_empty() or take["name"] in wanted:
			await _play(take)


func _play(take: Dictionary) -> void:
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	var first: int

	_player.velocity = Vector3.ZERO
	_player.global_position = _spot
	(_player.get_node(^"CameraYaw") as Node3D).global_rotation.y = _yaw
	(_player.get_node(^"CharacterModel") as Node3D).global_rotation.y = _yaw + PI
	_caption.text = take["caption"]
	_keys.clear()

	for key: String in String(take["keys"]).split(" ", false):
		_read_key(key)

	_keys.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])
	await _wait(0.6)

	if take.has("foe") or take.has("boss"):
		_stand_a_foe(take, _spot + ahead * take["away"])

	if _foe is Boss:
		await _wait(BOSS_RISES)

	_seconds = 0.0
	_take = take
	_camera.fov = take.get("fov", 40.0)
	_focus = _player.global_position

	if _foe != null:
		_focus = _focus.lerp(_foe.global_position, 0.5)

	_place_camera()
	await get_tree().process_frame
	first = Engine.get_process_frames()

	while _seconds < take["seconds"]:
		await get_tree().process_frame

	print("CUT %d %d %s" % [first, Engine.get_process_frames(), take["name"]])
	_take = {}

	if _foe != null:
		(_player.get_node(^"TargetLock") as TargetLock).release()
		_foe.queue_free()
		_foe = null

	await _wait(1.2)


func _stand_a_foe(take: Dictionary, spot: Vector3) -> void:
	_foe = Boss.new(StringName(take["boss"])) if take.has("boss") else Creature.new()

	if take.has("foe"):
		_foe.species = Creature.Species[String(take["foe"]).to_upper()]

	_dress(_foe)
	spot.y = _terrain.height_at(spot.x, spot.z)
	_foe.position = spot
	_foe.group = [_foe]
	_foe.ground = _terrain.height_at
	_foe.seed_random(5)
	add_child(_foe)
	_foe.look_at(_player.global_position * Vector3(1, 0, 1) + Vector3.UP * spot.y, Vector3.UP, true)
	_player.get_node(^"TargetLock").call(
		&"_lock_on", _foe.find_children("*", "CreatureBody", true, false)[0]
	)

	if take.get("is_tame", false):
		_foe.set_physics_process(false)

		return

	_foe.prey = _player

	if _foe is Boss:
		(_foe as Boss).rouse()


## What a film gives the foe before it stands.
func _dress(_foe_to_dress: Creature) -> void:
	pass


func _place_camera() -> void:
	var offset: Vector3 = _take["camera"]
	var apart: float = 0.0

	if _foe != null:
		apart = _player.global_position.distance_to(_foe.global_position)

	_width = lerpf(_width, clampf(apart / NEAR_FIGHT, 1.0, _widest), 0.08)
	offset.x *= _width

	var eye: Vector3 = _focus + Vector3(offset.x, 0.0, -offset.z).rotated(Vector3.UP, _yaw)

	eye.y = maxf(_terrain.height_at(eye.x, eye.z) + 0.6, _focus.y + offset.y)
	_camera.look_at_from_position(
		eye, _focus + Vector3.UP * LOOK_HEIGHT * maxf(1.0, offset.y / 1.6)
	)


func _read_key(key: String) -> void:
	var at: float = key.get_slice(":", 0).to_float()
	var action: String = key.get_slice(":", 1)
	var how: String = action.left(1)

	_keys.append([at, StringName(action.substr(1)), how != "-"])

	if how == "*":
		_keys.append([at + TAP_SECONDS, StringName(action.substr(1)), false])


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return fallback
