extends Node3D
## O balcão do ferreiro na praça de verdade: o jogador para na frente dele, o aviso "F: Talk"
## aparece (primeiro print) e um toque de F, pelo mesmo evento de entrada do jogo, abre a loja
## (segundo print, _1). Argumentos (depois de --): --shot-out=<png> [--shop=0..4] (ShopCatalog.Shop)

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const HEADLESS_DISPLAY: String = "headless"
const SETTLE_SECONDS: float = 2.0
## O jogador fica nesta distância à frente do lojista; a câmera, atrás e acima do ombro dele.
const PLAYER_DISTANCE: float = 1.8
const CAMERA_BACK: float = 3.2
const CAMERA_HEIGHT: float = 2.2
const LOOK_HEIGHT: float = 1.5

var _arguments: Dictionary[String, String] = {}

@onready var _hub: Node3D = $Hub
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""

	_run.call_deferred()


func _run() -> void:
	var shop: ShopCatalog.Shop = _arguments.get("--shop", "0").to_int() as ShopCatalog.Shop
	var keeper: Node3D = _hub.get_node("Townsfolk/%s" % ShopCatalog.SHOPS[shop]["keeper"])
	var player: PlayerController = _hub.get_node("Player")
	var front: Vector3 = keeper.global_basis.z
	var press: InputEventAction = InputEventAction.new()

	_hub.start_playing(CharacterSelect.Choice.MALE)
	player.global_position = keeper.global_position + front * PLAYER_DISTANCE
	_camera.global_position = (
		keeper.global_position
		+ front * (PLAYER_DISTANCE + CAMERA_BACK)
		+ Vector3.UP * CAMERA_HEIGHT
	)
	_camera.look_at(keeper.global_position + Vector3.UP * LOOK_HEIGHT)
	_camera.make_current()

	while not _hub.is_settled():
		await get_tree().process_frame

	await get_tree().create_timer(SETTLE_SECONDS).timeout

	if DisplayServer.get_name() == HEADLESS_DISPLAY or not _arguments.has("--shot-out"):
		print("SHOT skipped (headless)")
		get_tree().quit()

		return

	await RenderingServer.frame_post_draw
	_save(0)
	press.action = ShopCounter.PROMPT_ACTION
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().create_timer(0.6, true, false, true).timeout
	await RenderingServer.frame_post_draw
	_save(1)
	get_tree().quit()


func _save(index: int) -> void:
	var output: String = _arguments["--shot-out"]
	var path: String = "%s_%d.%s" % [output.get_basename(), index, output.get_extension()]

	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)
