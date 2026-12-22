extends Node3D
## Folha do set do cavaleiro vestido no herói de verdade (player.tscn, Inventory, armas nas mãos ou
## guardadas, capa balançando), em poses dos clipes do jogo. Cada tomada anda o corpo na velocidade
## do gesto até o instante pedido. Sai <shot-out>_male.png e <shot-out>_female.png.
## bash foto.sh <worktree> tests/shots/knight_wear_shots.tscn <saida.png>

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BODY_BY_SEX: Dictionary[String, PackedScene] = {
	"male": preload("res://art/characters/adventurer_male.gltf"),
	"female": preload("res://art/characters/adventurer_female.gltf"),
}
const HAIR_COLOR: Color = Color(0.29, 0.204, 0.149)
const OUTPUT_ARGUMENT: String = "--shot-out="
## Peças do set que ficam de fora (conjunto misturado com a roupa do herói) e quantas tomadas.
const WITHOUT_ARGUMENT: String = "--without="
const COUNT_ARGUMENT: String = "--count="
## clipe, instante (s), velocidade (m/s), arma na mão, duas mãos, ângulo da câmera (graus; 0 =
## frente, 90 = lado esquerdo, 180 = costas)
const SHOTS: Array[Array] = [
	[&"ual1/Idle", 0.6, 0.0, false, false, 0.0],
	[&"ual1/Idle", 0.6, 0.0, false, false, 40.0],
	[&"melee/Idle_Armed", 0.5, 0.0, true, false, 25.0],
	[&"combat/Run", 0.45, 5.0, false, false, 90.0],
	[&"combat/Run", 0.7, 5.0, false, false, 150.0],
	[&"melee/Run_Armed", 0.4, 5.0, true, false, 40.0],
	[&"melee/Roll_Armed", 0.4, 5.0, true, false, 90.0],
	[&"melee/Roll_Armed", 0.7, 5.0, true, false, 90.0],
	[&"melee/Heavy_Overhead_2H", 0.2, 0.0, true, true, 20.0],
	[&"melee/Heavy_Overhead_2H", 0.3, 0.0, true, true, 60.0],
	[&"melee/Blocking", 0.4, 0.0, true, false, 30.0],
	[&"ual1/Crouch_Idle", 0.6, 0.0, false, false, 70.0],
	[&"ual1/Sitting_Idle", 0.6, 0.0, false, false, 60.0],
	[&"ual1/Idle", 0.6, 0.0, false, false, 180.0],
]
## Segundos no passo antes da tomada, para a capa assentar; gestos de uma vez só partem da guarda.
const SETTLE_SECONDS: float = 1.8
const ONE_SHOT_CLIPS: Dictionary[StringName, StringName] = {
	&"melee/Roll_Armed": &"melee/Run_Armed",
	&"melee/Heavy_Overhead_2H": &"melee/Idle_Armed_2H",
}
const COLUMNS: int = 7
const TILE: Vector2i = Vector2i(560, 756)

var _player: PlayerController
var _model: CharacterModel
var _hands: WeaponHands
var _camera: Camera3D
var _left_out: PackedStringArray = PackedStringArray()
var _count: int = SHOTS.size()


func _ready() -> void:
	var output: String = "user://knight.png"

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT):
			output = argument.trim_prefix(OUTPUT_ARGUMENT)
		elif argument.begins_with(WITHOUT_ARGUMENT):
			_left_out = argument.trim_prefix(WITHOUT_ARGUMENT).split(",")
		elif argument.begins_with(COUNT_ARGUMENT):
			_count = int(argument.trim_prefix(COUNT_ARGUMENT))

	_camera = $Camera

	for sex: String in BODY_BY_SEX:
		await _shoot_body(sex, "%s_%s.png" % [output.get_basename(), sex])

	get_tree().quit()


func _shoot_body(sex: String, path: String) -> void:
	var sheet: Image = Image.create_empty(
		TILE.x * COLUMNS, TILE.y * ceili(float(SHOTS.size()) / COLUMNS), false, Image.FORMAT_RGB8
	)

	_player = PLAYER_SCENE.instantiate()
	add_child(_player)
	_model = _player.get_node("CharacterModel")
	_hands = _player.get_node("WeaponHands")
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	_model.set_body(BODY_BY_SEX[sex], HAIR_COLOR)
	_wear()

	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	for index in _count:
		var tile: Image = await _shoot(SHOTS[index])

		sheet.blit_rect(
			tile,
			Rect2i(Vector2i.ZERO, TILE),
			Vector2i(index % COLUMNS, floori(float(index) / COLUMNS)) * TILE
		)

	sheet.save_png(path)
	print("SHOT ", path)
	_player.queue_free()
	await get_tree().process_frame


func _wear() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	# com a espada dele: guardada, vai nas costas junto do broquel
	for piece: StringName in BossPrizes.KNIGHT_SET + [&"oathbreaker"]:
		if _left_out.has(piece):
			continue

		inventory.add_item(piece, 1)
		inventory.equip(piece)


func _shoot(shot: Array) -> Image:
	var seconds: float = shot[1]
	var settled_at: float
	var before: float

	_hands.set_armed(shot[3])
	_hands._grip_after_switch = [shot[4], false]
	_hands._take_grip()
	_model.play_animation(ONE_SHOT_CLIPS.get(shot[0], shot[0]))
	settled_at = Time.get_ticks_msec() + SETTLE_SECONDS * 1000.0

	while Time.get_ticks_msec() < settled_at:
		await _step(shot)

	if ONE_SHOT_CLIPS.has(shot[0]):
		_model.play_animation(shot[0], 1.0, 0.1)

	# até o quadro em que o clipe cruza o instante (num laço, a volta seguinte também serve)
	before = _model.animation_seconds()

	while before >= seconds or _model.animation_seconds() < seconds:
		before = _model.animation_seconds()
		await _step(shot)

	await RenderingServer.frame_post_draw

	return _photo()


## Um quadro do gesto: o corpo anda e a câmera vai com ele.
func _step(shot: Array) -> void:
	var angle: float = deg_to_rad(shot[5])
	var target: Vector3

	_player.global_position += Vector3.BACK * float(shot[2]) * get_process_delta_time()
	target = _player.global_position + Vector3(0.0, 1.05, 0.0)
	_camera.make_current()
	_camera.global_position = target + Vector3(sin(angle) * 5.0, 0.7, cos(angle) * 5.0)
	_camera.look_at(target)
	await get_tree().process_frame


func _photo() -> Image:
	var image: Image = get_viewport().get_texture().get_image()
	var width: int = roundi(image.get_height() * float(TILE.x) / TILE.y)

	image = image.get_region(
		Rect2i(roundi((image.get_width() - width) / 2.0), 0, width, image.get_height())
	)
	image.convert(Image.FORMAT_RGB8)
	image.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)

	return image
