extends Node3D
## O cavaleiro renegado colorido, no renderizador do jogo: frente, três quartos, lado e costas, de
## dia e de noite, e de perto. Sai <shot-out>_day.png, <shot-out>_night.png.
## bash foto.sh <worktree> tests/shots/knight_color_shots.tscn <saida.png>

const KNIGHT: PackedScene = preload("res://features/floor/knight_model.tscn")
const OUTPUT_ARGUMENT: String = "--shot-out="
## ângulo da câmera (graus; 0 = frente, 90 = lado esquerdo), altura do alvo, distância
const VIEWS: Array[Vector3] = [
	Vector3(14.0, 1.12, 5.2),
	Vector3(45.0, 1.12, 5.2),
	Vector3(90.0, 1.12, 5.2),
	Vector3(180.0, 1.12, 5.2),
	Vector3(20.0, 1.55, 2.2),
]
const TILE: Vector2i = Vector2i(640, 900)
const SETTLE_SECONDS: float = 2.0

@onready var _camera: Camera3D = $Camera
@onready var _sun: DirectionalLight3D = $Sun
@onready var _rim: DirectionalLight3D = $RimLight
@onready var _environment: Environment = $WorldEnvironment.environment


func _ready() -> void:
	var output: String = "user://knight_color.png"
	var knight: KnightModel = KNIGHT.instantiate()

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT):
			output = argument.trim_prefix(OUTPUT_ARGUMENT)

	add_child(knight)
	await _shoot("%s_day.png" % output.get_basename())
	_fall_night()
	await _shoot("%s_night.png" % output.get_basename())
	get_tree().quit()


func _fall_night() -> void:
	_sun.light_energy = 0.12
	_sun.light_color = Color(0.6, 0.72, 1.0)
	_rim.light_energy = 0.08
	_environment.background_energy_multiplier = 0.05
	_environment.ambient_light_energy = 0.6
	_environment.fog_light_energy = 0.04


func _shoot(path: String) -> void:
	var sheet: Image = Image.create_empty(TILE.x * VIEWS.size(), TILE.y, false, Image.FORMAT_RGB8)

	await get_tree().create_timer(SETTLE_SECONDS).timeout

	for index in VIEWS.size():
		var turn: float = deg_to_rad(VIEWS[index].x)
		var target: Vector3 = Vector3(0.0, VIEWS[index].y, 0.0)

		_camera.position = target + Vector3(sin(turn), 0.06, cos(turn)) * VIEWS[index].z
		_camera.look_at(target)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		sheet.blit_rect(_photo(), Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x * index, 0))

	sheet.save_png(path)
	print("SHOT ", path)


func _photo() -> Image:
	var image: Image = get_viewport().get_texture().get_image()
	var width: int = roundi(image.get_height() * float(TILE.x) / TILE.y)

	image = image.get_region(
		Rect2i(roundi((image.get_width() - width) / 2.0), 0, width, image.get_height())
	)
	image.convert(Image.FORMAT_RGB8)
	image.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)

	return image
