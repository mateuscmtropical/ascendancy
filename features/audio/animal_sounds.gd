class_name AnimalSounds
extends Node3D
## Sons de um bicho: o chamado solto de tempos em tempos (relincho, mugido, grunhido) e os cascos.
## Os cascos soam pela distância que o nó andou (steps_per_meter) ou quando o dono chama step() no
## instante em que a pata toca o chão. Longe da câmera nada toca e a espera do chamado não anda:
## o bicho chama logo depois de o jogador chegar perto, não no meio do caminho.

const HEARING_DISTANCE: float = 50.0
const HEARING_DISTANCE_SQ: float = HEARING_DISTANCE * HEARING_DISTANCE
const CALL_BUS: StringName = &"Ambient"
const STEP_BUS: StringName = &"Effects"
## Um teletransporte (o dono reposicionado) não vira uma rajada de passos.
const MAX_STEPS_PER_FRAME: float = 1.0
## Entre dois chamados de bichos quaisquer (VoiceBudget): a manada não muge toda junta.
const CALL_GAP_SECONDS: float = 3.0

@export var calls: AudioStream
## Espera entre dois chamados (s).
@export var call_gap_seconds: Vector2 = Vector2(20.0, 45.0)
@export var calls_volume_db: float = -4.0
@export var steps: AudioStream
## Batidas de casco por metro andado (as quatro patas); 0 = o dono chama step().
@export var steps_per_meter: float = 0.0
@export var steps_volume_db: float = -12.0
## Tom do bicho inteiro (porco mais agudo, mula mais grave); o sorteio do conjunto vem por cima.
@export var voice_pitch: float = 1.0

var _call_player: AudioStreamPlayer3D
var _step_player: AudioStreamPlayer3D
var _seconds_to_call: float = 0.0
var _step_progress: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()
	_seconds_to_call = _random.randf_range(call_gap_seconds.x * 0.3, call_gap_seconds.y)
	_call_player = _add_player(calls, calls_volume_db, CALL_BUS)
	_step_player = _add_player(steps, steps_volume_db, STEP_BUS)
	_last_position = global_position


func _physics_process(delta: float) -> void:
	var here: Vector3 = global_position

	if not is_heard():
		_last_position = here

		return

	if steps_per_meter > 0.0 and here != _last_position:
		_count_steps(here.distance_to(_last_position))

	_last_position = here
	_seconds_to_call -= delta

	if _seconds_to_call <= 0.0:
		call_out()


## A pata tocou o chão agora.
func step() -> void:
	if steps == null or not is_heard():
		return

	_step_player.play()


func call_out() -> void:
	_seconds_to_call = _random.randf_range(call_gap_seconds.x, call_gap_seconds.y)

	if calls == null or not VoiceBudget.claim(&"animal_call", CALL_GAP_SECONDS):
		return

	_call_player.play()


func is_heard() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()

	if camera == null:
		return false

	return camera.global_position.distance_squared_to(global_position) < HEARING_DISTANCE_SQ


## Troca o som dos cascos (o piso mudou) sem cortar a batida que está soando.
func set_steps(next_steps: AudioStream) -> void:
	if steps == next_steps:
		return

	steps = next_steps
	_step_player.stream = next_steps


func _count_steps(moved: float) -> void:
	if steps_per_meter <= 0.0:
		return

	_step_progress += minf(moved * steps_per_meter, MAX_STEPS_PER_FRAME)

	if _step_progress < 1.0:
		return

	_step_progress -= 1.0
	step()


func _add_player(stream: AudioStream, volume_db: float, bus: StringName) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	player.stream = stream
	player.volume_db = volume_db
	player.bus = bus
	player.pitch_scale = voice_pitch
	player.max_distance = HEARING_DISTANCE
	player.max_polyphony = 2
	add_child(player)

	return player
