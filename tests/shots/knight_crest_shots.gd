extends Node3D
## O penacho de poder do cavaleiro no herói e no chefe, no ângulo do print do dono (de costas, a
## câmera um pouco acima, a espada guardada, sem capa): parado e correndo, de noite e de dia, e uma
## tira de quadros seguidos. Sai <shot-out>_hero.png, _strip.png e _boss.png.
## Rodar com --fixed-fps 30: o tempo é contado em quadros.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const KNIGHT: PackedScene = preload("res://features/floor/knight_model.tscn")
const BODIES: Array[PackedScene] = [
	preload("res://art/characters/adventurer_male.gltf"),
	preload("res://art/characters/adventurer_female.gltf"),
]
const HAIR_COLOR: Color = Color(0.29, 0.204, 0.149)
const OUTPUT_ARGUMENT: String = "--shot-out="
const TILE: Vector2i = Vector2i(560, 640)
const SETTLE_FRAMES: int = 50
const RUN_SPEED: float = 5.0
const STRIP_FRAMES: int = 16
const BACK: float = 172.0

var _is_night: bool = false
var _subject: Node3D
var _speed: float = 0.0

@onready var _camera: Camera3D = $Camera
@onready var _sun: DirectionalLight3D = $Sun
@onready var _rim: DirectionalLight3D = $RimLight
@onready var _environment: Environment = $WorldEnvironment.environment


func _ready() -> void:
	var output: String = "user://knight_crest.png"

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT):
			output = argument.trim_prefix(OUTPUT_ARGUMENT)

	output = output.get_basename()
	await _shoot_heroes(output)
	await _shoot_boss(output)
	get_tree().quit()


func _process(delta: float) -> void:
	if _subject != null:
		_subject.position.z += _speed * delta


func _shoot_heroes(output: String) -> void:
	var tiles: Array[Image] = []
	var strip: Array[Image] = []

	for body in BODIES:
		var model: CharacterModel = await _dress(body)

		for is_night: bool in [true, false]:
			_light(is_night)
			model.play_animation(&"ual1/Idle")
			_speed = 0.0
			tiles.append(await _take(BACK, 4.6, 0.95))
			model.play_animation(&"combat/Run")
			_speed = RUN_SPEED
			tiles.append(await _take(BACK, 4.6, 0.95))

		if strip.is_empty():
			_light(true)
			strip.append_array(await _film(model))

		_subject.queue_free()
		_subject = null
		await get_tree().process_frame

	_save(tiles, 4, "%s_hero.png" % output)
	_save(strip, 8, "%s_strip.png" % output)


## Parado, arranca e para: um quadro a cada três, de perto e de lado.
func _film(model: CharacterModel) -> Array[Image]:
	var frames: Array[Image] = []

	_speed = 0.0
	model.play_animation(&"ual1/Idle")
	await _wait(SETTLE_FRAMES)

	for index in STRIP_FRAMES:
		if index == 4:
			model.play_animation(&"combat/Run")
			_speed = RUN_SPEED
		elif index == 12:
			model.play_animation(&"ual1/Idle")
			_speed = 0.0

		await _wait(3)
		frames.append(await _photo(125.0, 2.4, 1.6))

	return frames


func _shoot_boss(output: String) -> void:
	var tiles: Array[Image] = []

	_subject = KNIGHT.instantiate()
	add_child(_subject)

	for is_night: bool in [true, false]:
		_light(is_night)

		for turn: float in [14.0, 90.0, 180.0]:
			tiles.append(await _take(turn, 4.8, 1.2))

	_save(tiles, 6, "%s_boss.png" % output)


func _dress(body: PackedScene) -> CharacterModel:
	var model: CharacterModel
	var inventory: Inventory

	_subject = PLAYER_SCENE.instantiate()
	add_child(_subject)
	_subject.set_physics_process(false)
	_subject.set_process_unhandled_input(false)
	model = _subject.get_node("CharacterModel")
	model.set_body(body, HAIR_COLOR)
	inventory = _subject.get_node("Inventory")

	for piece: StringName in BossPrizes.KNIGHT_SET + [&"oathbreaker"]:
		if piece != &"capa_cavaleiro":
			inventory.add_item(piece, 1)
			inventory.equip(piece)

	(_subject.get_node("WeaponHands") as WeaponHands).set_armed(false)

	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	await get_tree().process_frame

	return model


func _light(is_night: bool) -> void:
	if is_night == _is_night:
		return

	_is_night = is_night
	_sun.light_energy = 0.12 if is_night else 1.3
	_rim.light_energy = 0.08 if is_night else 0.5
	_environment.background_energy_multiplier = 0.05 if is_night else 1.0
	_environment.ambient_light_energy = 0.6 if is_night else 1.0
	_environment.fog_light_energy = 0.04 if is_night else 1.0


func _wait(frames: int) -> void:
	for frame in frames:
		await get_tree().process_frame


func _take(turn: float, distance: float, height: float) -> Image:
	await _wait(SETTLE_FRAMES)

	return await _photo(turn, distance, height)


func _photo(turn: float, distance: float, height: float) -> Image:
	var target: Vector3 = _subject.global_position + Vector3.UP * height
	var image: Image
	var width: int

	_camera.make_current()
	_camera.global_position = (
		target + Vector3(sin(deg_to_rad(turn)), 0.32, cos(deg_to_rad(turn))) * distance
	)
	_camera.look_at(target)
	await RenderingServer.frame_post_draw
	image = get_viewport().get_texture().get_image()
	width = roundi(image.get_height() * float(TILE.x) / TILE.y)
	image = image.get_region(
		Rect2i(roundi((image.get_width() - width) / 2.0), 0, width, image.get_height())
	)
	image.convert(Image.FORMAT_RGB8)
	image.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)

	return image


func _save(tiles: Array[Image], columns: int, path: String) -> void:
	var rows: int = ceili(float(tiles.size()) / columns)
	var sheet: Image = Image.create_empty(TILE.x * columns, TILE.y * rows, false, Image.FORMAT_RGB8)

	for index in tiles.size():
		sheet.blit_rect(
			tiles[index],
			Rect2i(Vector2i.ZERO, TILE),
			Vector2i(index % columns, floori(float(index) / columns)) * TILE
		)

	sheet.save_png(path)
	print("SHOT ", path)
