class_name CalmStormDirector
extends Node
## Vídeo "Calmaria e tempestade": o mundo em paz (campo, borboletas, pólen, fumaça das chaminés)
## e depois as magias da heroína quebrando tudo; cada corte da tempestade cai no clarão de uma
## magia. Uma câmera de cinema própria anda entre duas poses por tomada; a heroína é o
## PlayerController do jogo com as teclas seguradas pelo diretor e as magias disparadas pelos
## mesmos métodos que o clique chama. As tomadas de CalmStormShots vão em sequência, cada uma
## teleportando, acertando a hora do céu e esperando SETTLE_SECONDS (cortado na edição,
## tools_src/cut_calm_storm.py). Gravar com
## env RECORD_FPS=60 bash tools_src/record.sh tests/promo/calm_storm.tscn <saida.avi> [--shots=a,b].
## Prints de conferência: tools_src/shot.sh com --shot-out e --shot-times.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SHOTS_ARGUMENT: String = "--shots="
const SHOT_ARGUMENT: String = "--shot-out="
const SHOT_CAPTURE: Script = preload("res://tests/shots/shot_capture.gd")
const HEROINE: CharacterSelect.Choice = CharacterSelect.Choice.FEMALE
## Começo de cada tomada que fica fora do vídeo: o mundo em volta carrega e o corpo assenta.
const SETTLE_SECONDS: float = 1.0
const PROMPT_NODE_NAME: String = "Prompt"
const RECORDING_QUALITY: Dictionary[GameSettings.Setting, int] = {
	GameSettings.Setting.MSAA: 3,
	GameSettings.Setting.SCREEN_SPACE_AA: 2,
	GameSettings.Setting.SHADOWS: 3,
	GameSettings.Setting.AMBIENT_OCCLUSION: 1,
	GameSettings.Setting.INDIRECT_LIGHT: 1,
	GameSettings.Setting.GLOW: 1,
}
const MOVE_ACTIONS: Array[StringName] = [&"move_forward", &"walk", &"sprint"]

@export var hub: Hub

var _player: PlayerController
var _model: CharacterModel
var _camera_yaw: PlayerCamera
var _camera_pitch: Node3D
var _streamer: WildsStreamer
var _camera: Camera3D = Camera3D.new()
var _shots: Array[Dictionary] = []
var _shot_index: int = -1
var _shot_elapsed: float = 0.0
var _next_event: int = 0
## Base da tomada: chão no lugar da heroína, rumo para onde ela olha (frente local = +Z).
var _frame: Transform3D = Transform3D.IDENTITY
## O chão do lugar já foi achado (o pedaço do mundo gerado carregou) e a heroína pousou nele.
var _is_grounded: bool = false
var _event_players: Dictionary[String, Callable] = {
	"walk": _hold.bind([&"move_forward", &"walk"] as Array[StringName]),
	"run": _hold.bind([&"move_forward"] as Array[StringName]),
	"stop": _hold.bind([] as Array[StringName]),
	"charge": _charge,
	"release": _release,
}


func _ready() -> void:
	var wanted: PackedStringArray = _read_wanted_shots()

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.show_scenery()
	hub.preview_choice(HEROINE)
	_player = hub.get_node("Player") as PlayerController
	_model = _player.get_node("CharacterModel") as CharacterModel
	_camera_yaw = _player.get_node("CameraYaw") as PlayerCamera
	_camera_pitch = _camera_yaw.get_node("CameraPitch") as Node3D
	_streamer = hub.get_node("WildsStreamer") as WildsStreamer
	_streamer.focus = _player
	_player.is_input_enabled = true
	_camera.fov = 50.0
	hub.add_child(_camera)
	_camera.make_current()

	for prompt in hub.find_children(PROMPT_NODE_NAME, "Label3D", true, false):
		(prompt as Node3D).hide()

	for setting in RECORDING_QUALITY:
		GameSettings.choose(setting, RECORDING_QUALITY[setting])

	for shot in CalmStormShots.SHOTS:
		if wanted.is_empty() or shot["name"] in wanted:
			_shots.append(shot)

	if SHOT_ARGUMENT in " ".join(OS.get_cmdline_user_args()):
		_add_shot_capture()

	_start_shot(0)


func _physics_process(delta: float) -> void:
	var shot: Dictionary = _shots[_shot_index]
	var play_seconds: float = _shot_elapsed - SETTLE_SECONDS

	_shot_elapsed += delta

	if not _is_grounded:
		_try_ground()

	_camera.make_current()
	_move_camera(shot, clampf(play_seconds / float(shot["seconds"]), 0.0, 1.0))
	_fire_due_events(shot, play_seconds)

	if play_seconds < float(shot["seconds"]):
		return

	if _shot_index + 1 < _shots.size():
		_start_shot(_shot_index + 1)
	else:
		get_tree().quit()


## Duração de cada tomada no vídeo cru, com a espera do começo (a edição usa a mesma conta).
static func raw_seconds(shot: Dictionary) -> float:
	return SETTLE_SECONDS + float(shot["seconds"])


func _start_shot(index: int) -> void:
	var shot: Dictionary = _shots[index]
	var spot: Vector2 = shot["spot"]
	var yaw: float = deg_to_rad(float(shot["facing"]))
	_shot_index = index
	_shot_elapsed = 0.0
	_next_event = 0
	_hold([])
	print("SHOT %s raw=%.2f" % [shot["name"], raw_seconds(shot)])
	hub.set_time_of_day(float(shot["time"]))
	_frame = Transform3D(Basis(Vector3.UP, yaw), Vector3(spot.x, 0.0, spot.y))
	_is_grounded = false
	_try_ground()
	_model.global_rotation.y = yaw
	_camera_yaw.global_rotation.y = yaw + PI
	_camera_pitch.rotation.x = 0.0


## Acha o chão no lugar (NAN enquanto o pedaço não carregou: a câmera já está lá e o puxa) e
## pousa a heroína nele.
func _try_ground() -> void:
	var ground: float = _streamer.height_at(_frame.origin.x, _frame.origin.z)

	_is_grounded = is_finite(ground)
	_frame.origin.y = ground if _is_grounded else _frame.origin.y
	_player.global_position = _frame.origin + Vector3.UP * 0.2
	_player.velocity = Vector3.ZERO


## Câmera entre as poses da tomada ([olho, alvo] no espaço da base), com saída e chegada suaves.
func _move_camera(shot: Dictionary, progress: float) -> void:
	var poses: Array = shot["camera"]
	var eased: float = smoothstep(0.0, 1.0, progress)
	var eye: Vector3 = (poses[0][0] as Vector3).lerp(poses[1][0], eased)
	var target: Vector3 = (poses[0][1] as Vector3).lerp(poses[1][1], eased)

	_camera.global_position = _frame * eye
	_camera.look_at(_frame * target)


func _fire_due_events(shot: Dictionary, play_seconds: float) -> void:
	var events: Array = shot.get("events", [])

	while _next_event < events.size() and play_seconds >= float(events[_next_event][0]):
		var event: Array = events[_next_event]

		_event_players[event[1]].call(event.slice(2))
		_next_event += 1


func _hold(held: Array) -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)

	for action: StringName in held:
		Input.action_press(action)


## [nome do nó da magia, alvo no espaço da base]: vira câmera do jogo e corpo para o alvo e carrega.
func _charge(arguments: Array) -> void:
	var spell: Node = _player.get_node(arguments[0] as String)
	var target: Vector3 = _frame * (arguments[1] as Vector3)
	var from: Vector3 = _player.global_position + Vector3.UP * 1.6
	var flat: Vector3 = Vector3(target.x - from.x, 0.0, target.z - from.z)

	_hold([])
	_model.global_rotation.y = atan2(flat.x, flat.z)
	_camera_yaw.global_rotation.y = atan2(-flat.x, -flat.z)
	_camera_pitch.rotation.x = atan2(target.y - from.y, flat.length())

	if spell.has_method(&"aim_at"):
		spell.aim_at(target)

	(_player.get_node("SpellCaster") as SpellCaster).aim_at(target)
	spell.begin_charge()


func _release(arguments: Array) -> void:
	_player.get_node(arguments[0] as String).release()


func _add_shot_capture() -> void:
	var capture: Node = Node.new()

	capture.name = "ShotCapture"
	capture.set_script(SHOT_CAPTURE)
	add_child(capture)


func _read_wanted_shots() -> PackedStringArray:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(SHOTS_ARGUMENT):
			return argument.trim_prefix(SHOTS_ARGUMENT).split(",")

	return PackedStringArray()
