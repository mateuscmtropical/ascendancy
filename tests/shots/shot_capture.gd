extends Node
## Tira um print da cena sem roubar foco: janela fora da tela, espera, salva PNG e fecha.
## Argumentos (depois de --): --shot-out=<caminho.png>
## [--camera=<NomeDaCamera3D>] [--shot-delay=<segundos>]
## [--press-action=<ação do InputMap>] [--hide-ui] [--shot-times=<s>,<s>,...]
## Com --shot-times sai um print por instante (segundos desde o começo da cena), cada um em
## <caminho>_<índice>.png, e a cena fecha depois do último.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const OUTPUT_ARGUMENT: String = "--shot-out="
const CAMERA_ARGUMENT: String = "--camera="
const DELAY_ARGUMENT: String = "--shot-delay="
const PRESS_ACTION_ARGUMENT: String = "--press-action="
const HIDE_UI_ARGUMENT: String = "--hide-ui"
const TIMES_ARGUMENT: String = "--shot-times="
const HEADLESS_DISPLAY: String = "headless"

@export var seconds_before_capture: float = 1.5

var _output_path: String = "user://shot.png"
var _capture_times: PackedFloat64Array = []


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	_read_arguments()
	_capture_after_warmup()


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT):
			_output_path = argument.trim_prefix(OUTPUT_ARGUMENT)

		if argument.begins_with(DELAY_ARGUMENT):
			seconds_before_capture = argument.trim_prefix(DELAY_ARGUMENT).to_float()

		if argument.begins_with(TIMES_ARGUMENT):
			_capture_times = argument.trim_prefix(TIMES_ARGUMENT).split_floats(",")

		if argument.begins_with(CAMERA_ARGUMENT):
			_make_camera_current.call_deferred(argument.trim_prefix(CAMERA_ARGUMENT))

		if argument == HIDE_UI_ARGUMENT:
			_hide_interface.call_deferred()

		if argument.begins_with(PRESS_ACTION_ARGUMENT):
			_press_action.call_deferred(argument.trim_prefix(PRESS_ACTION_ARGUMENT))


func _make_camera_current(camera_name: String) -> void:
	var camera: Camera3D = get_parent().find_child(camera_name, true, false) as Camera3D

	camera.make_current()


## Esconde menus e contadores (toda CanvasLayer) para o print mostrar só o mundo.
func _hide_interface() -> void:
	var layers: Array[Node] = get_tree().root.find_children("*", "CanvasLayer", true, false)

	# A cor da cena da explosão (SpellGrade) e o quadro de impacto são do mundo, não do HUD: ficam.
	for layer in layers:
		if not (layer is SpellGrade or layer is ImpactFrame):
			(layer as CanvasLayer).hide()


## Evento interno do jogo (não vai para janela nenhuma): abre menus para o print.
func _press_action(action_name: String) -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = action_name
	press.pressed = true
	Input.parse_input_event(press)


func _capture_after_warmup() -> void:
	var waited: float = 0.0

	if _capture_times.is_empty():
		_capture_times = [seconds_before_capture]

	for index in _capture_times.size():
		await get_tree().create_timer(_capture_times[index] - waited).timeout

		waited = _capture_times[index]

		# Renderer dummy nunca emite frame_post_draw: no headless só valida que a cena carrega.
		if DisplayServer.get_name() == HEADLESS_DISPLAY:
			print("SHOT skipped (headless)")

			break

		await RenderingServer.frame_post_draw

		_save_frame(_path_for(index))

	get_tree().quit()


## Com um print só, o caminho pedido; com vários, o índice entra antes da extensão.
func _path_for(index: int) -> String:
	if _capture_times.size() == 1:
		return _output_path

	return "%s_%d.%s" % [_output_path.get_basename(), index, _output_path.get_extension()]


func _save_frame(path: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()

	image.save_png(path)
	print("SHOT ", path, " fps=", Engine.get_frames_per_second())
