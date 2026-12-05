extends Node3D
## A bola de fogo carregando na mão do jogador, no mundo gerado: prints da cor e do vórtice de fitas
## (FireballSwirl) em instantes da carga. A carga começa quando o mundo em volta assenta e não é
## solta (cheia, a bola espera na mão).
## Argumentos (depois de --): [--shot-out=<png>] [--shot-times=s,s,...] (segundos desde o começo da
## carga; vários: _<índice> antes da extensão) [--view=front|player] (front: de frente e de lado
## para a bola, a CLOSE_DISTANCE; player: a câmera do ombro) [--yaw=graus] [--pitch=graus].

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const HEADLESS_DISPLAY: String = "headless"
const SETTLE_SECONDS: float = 1.0
## Câmera de frente: distância da bola, quanto vai para o lado e para cima.
const CLOSE_DISTANCE: float = 3.4
const SIDE_SHARE: float = 0.55
const CLOSE_LIFT: float = 0.8

var _arguments: Dictionary[String, String] = {}

@onready var _wilds: Wilds = $Wilds
@onready var _player: PlayerController = $Wilds/Player
@onready var _spell: FireballSpell = $Wilds/Player/FireballSpell
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""

	_run.call_deferred()


func _run() -> void:
	var times: PackedFloat64Array = _arguments.get("--shot-times", "1").split_floats(",")
	var started: int

	_aim_player()

	while not _wilds.is_settled():
		await get_tree().process_frame

	await get_tree().create_timer(SETTLE_SECONDS).timeout

	_spell.begin_charge()
	started = Time.get_ticks_usec()

	if DisplayServer.get_name() == HEADLESS_DISPLAY or not _arguments.has("--shot-out"):
		await get_tree().create_timer(times[times.size() - 1]).timeout
		print("SHOT skipped (headless)")
		get_tree().quit()

		return

	for index in times.size():
		var elapsed: float = (Time.get_ticks_usec() - started) / 1000000.0

		await get_tree().create_timer(maxf(times[index] - elapsed, 0.0)).timeout

		_place_camera()
		await RenderingServer.frame_post_draw

		_save(index, times.size())

	get_tree().quit()


func _aim_player() -> void:
	var yaw_node: Node3D = _player.get_node("CameraYaw")
	var pitch_node: Node3D = _player.get_node("CameraYaw/CameraPitch")
	var model: Node3D = _player.get_node("CharacterModel")

	yaw_node.rotation.y = deg_to_rad(_arguments.get("--yaw", "0").to_float())
	# O modelo olha para +Z e a câmera para -Z: de costas para a câmera, a bola fica à frente dela.
	model.rotation.y = yaw_node.rotation.y + PI
	pitch_node.rotation.x = deg_to_rad(_arguments.get("--pitch", "-8").to_float())


func _place_camera() -> void:
	var ball: Vector3 = _spell.hand_point()
	var forward: Vector3 = _spell.throw_direction(ball)
	var side: Vector3 = forward.cross(Vector3.UP)
	var away: Vector3 = (forward + side * SIDE_SHARE).normalized()

	if _arguments.get("--view", "front") == "player":
		_player.make_camera_current()

		return

	_camera.global_position = ball + away * CLOSE_DISTANCE + Vector3.UP * CLOSE_LIFT
	_camera.look_at(ball)
	_camera.make_current()


func _save(index: int, count: int) -> void:
	var output: String = _arguments["--shot-out"]
	var path: String = output
	var image: Image = get_viewport().get_texture().get_image()

	if count > 1:
		path = "%s_%d.%s" % [output.get_basename(), index, output.get_extension()]

	image.save_png(path)
	print("SHOT ", path, " fps=", Engine.get_frames_per_second())
