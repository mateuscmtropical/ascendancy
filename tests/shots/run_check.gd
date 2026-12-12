extends Node
## Conferência da corrida no jogo de verdade: o jogador no campo, câmera do jogo atrás e de lado,
## anda (W) e corre (Shift+W) desarmado, saca a espada e repete. Gravar:
## env RECORD_FPS=30 bash tools_src/record.sh tests/shots/run_check.tscn <saida.avi> [--side]
## --side põe a câmera de lado (vê braço, espada e escudo); sem ele, atrás como quem joga.

const CHOICE: CharacterSelect.Choice = CharacterSelect.Choice.MALE
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
## Campo aberto a leste da vila (o mesmo da tomada boar_pack do trailer), sem cerca na frente.
const START: Vector2 = Vector2(150.0, -80.0)
const FACING: float = deg_to_rad(110.0)
const SETTLE_SECONDS: float = 2.0
const RAY_REACH: float = 300.0
## [segundo depois de assentar, ação, pressionada?]
const KEYS: Array[Array] = [
	[0.0, &"move_forward", true],
	[3.0, &"sprint", true],
	[6.0, &"sprint", false],
	[6.0, &"move_forward", false],
	[6.4, &"toggle_weapon", true],
	[6.5, &"toggle_weapon", false],
	[7.6, &"move_forward", true],
	[10.6, &"sprint", true],
	[13.6, &"sprint", false],
	[13.6, &"move_forward", false],
]
const END_SECONDS: float = 14.5
const SIDE_ARGUMENT: String = "--side"

@export var hub: Hub

var _player: PlayerController
var _seconds: float = 0.0
var _next_key: int = 0
var _side_camera: Camera3D = Camera3D.new()
var _is_side: bool = false


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.start_playing(CHOICE)
	hub.get_node("FpsCounter").hide()
	hub.set_time_of_day(0.2)
	_player = hub.get_node("Player") as PlayerController
	_is_side = SIDE_ARGUMENT in OS.get_cmdline_user_args()

	if _is_side:
		hub.add_child(_side_camera)
		_side_camera.make_current()


func _physics_process(delta: float) -> void:
	_seconds += delta

	if _seconds < SETTLE_SECONDS:
		_player.global_position = Vector3(START.x, _ground(START) + 0.1, START.y)
		_player.velocity = Vector3.ZERO
		_player.get_node("CharacterModel").global_rotation.y = FACING
		(_player.get_node("CameraYaw") as Node3D).global_rotation.y = FACING + PI

		return

	while _next_key < KEYS.size() and KEYS[_next_key][0] <= _seconds - SETTLE_SECONDS:
		var key: Array = KEYS[_next_key]
		var event: InputEventAction = InputEventAction.new()

		event.action = key[1]
		event.pressed = key[2]
		Input.parse_input_event(event)
		_next_key += 1

	if _is_side:
		var body: Vector3 = _player.global_position

		_side_camera.global_position = body + Vector3(0.0, 2.2, -5.0)
		_side_camera.look_at(body + Vector3.UP * 1.0)

	if _seconds > SETTLE_SECONDS + END_SECONDS:
		get_tree().quit()


func _ground(spot: Vector2) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(spot.x, RAY_REACH, spot.y),
		Vector3(spot.x, -RAY_REACH, spot.y),
		Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	return (hit["position"] as Vector3).y if not hit.is_empty() else 0.0
