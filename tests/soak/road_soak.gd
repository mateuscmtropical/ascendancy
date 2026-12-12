extends Node
## Caminhada de resistência pela avenida oeste (sai da vila pelo lado do ferreiro e vai até o pé da
## serra), ida e volta, com a heroína jogada pelas entradas de verdade. Imprime "BEAT" a cada
## segundo (posição, fps); quem roda olha o log: se os BEAT param com o processo vivo, travou.
## Roda na L4: ferramentas/colab/resiste.sh <worktree> res://tests/soak/road_soak.tscn [segundos]

const HEROINE: CharacterSelect.Choice = CharacterSelect.Choice.FEMALE
const ROUTE: Array[Vector3] = [
	Vector3(-102.0, 0.0, -57.0),
	Vector3(-118.0, 0.0, -57.0),
	Vector3(-145.0, 0.0, -53.0),
	Vector3(-180.0, 0.0, -45.0),
	Vector3(-215.0, 0.0, -50.0),
	Vector3(-255.0, 0.0, -64.0),
	Vector3(-295.0, 0.0, -58.0),
	Vector3(-330.0, 0.0, -48.0),
	Vector3(-370.0, 0.0, -44.0),
]
const SECONDS_ARGUMENT: String = "--soak-seconds="
const DEFAULT_SECONDS: float = 900.0

@export var hub: Hub

var _player: PlayerController
var _pilot: HeroPilot = HeroPilot.new()
var _clock: float = 0.0
var _next_beat: float = 1.0
var _is_going_out: bool = true
var _limit: float = DEFAULT_SECONDS


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(SECONDS_ARGUMENT):
			_limit = argument.trim_prefix(SECONDS_ARGUMENT).to_float()
	hub.start_playing(HEROINE)
	_player = hub.get_node("Player") as PlayerController
	_pilot.setup(_player)
	add_child(_pilot)
	_player.make_camera_current()
	print("SOAK thread_model=", ProjectSettings.get_setting("rendering/driver/threads/thread_model"))
	_walk()


func _physics_process(delta: float) -> void:
	_clock += delta
	_pilot.advance(delta)

	if not _pilot.is_steering():
		_is_going_out = not _is_going_out
		_walk()

	if _clock >= _next_beat:
		_next_beat += 1.0
		var spot: Vector3 = _player.global_position
		print("BEAT %d %.1f %.1f %.1f fps=%d" % [_clock, spot.x, spot.y, spot.z, Engine.get_frames_per_second()])

	if _clock >= _limit:
		print("SOAK_OK")
		get_tree().quit()


func _walk() -> void:
	var points: Array[Vector3] = ROUTE.duplicate()

	if not _is_going_out:
		points.reverse()
	print("SOAK leg ", "out" if _is_going_out else "back")
	_pilot.go_to(points, "trot")
