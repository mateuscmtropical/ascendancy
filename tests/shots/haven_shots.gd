extends Node3D
## Palco leve da rua de Glasshaven, com a luz do jogo e sem o mundo em volta: serve para ver uma
## peça sozinha ou a rua inteira pelo Vulkan por software. Argumentos (depois de --):
## --shot-out=<png> --eyes=<nome:x,norte,altura,alvo x,alvo norte,alvo altura;...> nos eixos da
## planta (metros a partir do portão) [--models=<peça,peça>] [--time-of-day=<0 a 1>]. Sem --models
## monta a rua (Glasshaven) e os arcos, com o chão em volta de --around=<leste,norte>.
## --contact liga a sombra de contato e --ssr o reflexo de tela.
## Imprime desenhos e triângulos de cada vista.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const MODEL_PATH: String = "res://art/glasshaven/%s.gltf"
const SETTLE_FRAMES: int = 30

## O zero da planta no mundo (sem a rua montada, a origem).
var _origin: Vector3 = Vector3.ZERO

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	var models: PackedStringArray = _argument("--models=", "").split(",", false)

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	add_child(WorldCompositor.new($WorldEnvironment, $DayNight.sun))
	ContactShadow.set_on("--contact" in OS.get_cmdline_user_args())
	$WorldEnvironment.environment.ssr_enabled = "--ssr" in OS.get_cmdline_user_args()

	for model in models:
		add_child((load(MODEL_PATH % model) as PackedScene).instantiate())

	if models.is_empty():
		_build_street()
	else:
		add_child(_field())

	_run.call_deferred()


## A rua inteira, com gente, luzes e o chão do mundo em volta dela.
func _build_street() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var place: WildsPlace = GlasshavenSite.place_among(terrain.clearing.pads.places)
	var around: PackedFloat64Array = _argument("--around=", "0,60").split_floats(",")
	var street: Glasshaven = Glasshaven.new(place, $DayNight, _camera)

	_origin = street.position
	_camera.position = _origin
	WildsFarGrass.open_world(Wilds.DEFAULT_SEED, terrain.clearing)
	add_child(street)
	add_child(ArchesView.new(terrain.height_at, _origin.y))

	for index in 36:
		@warning_ignore("integer_division")
		var chunk: Vector2i = (
			WildsChunk.coords_of(_origin.x + around[0], _origin.z - around[1])
			+ Vector2i(index % 6 - 3, index / 6 - 3)
		)
		var view: WildsChunkView = WildsChunkView.build(WildsChunkBuilder.build(terrain, chunk))

		add_child(view)
		view.set_shadowed(true)

	var smoke: ChimneySmoke = ChimneySmoke.new()

	smoke.day_night = $DayNight
	add_child(smoke)


func _run() -> void:
	var output: String = _argument("--shot-out=", "user://haven.png").trim_suffix(".png")

	for eye in _argument("--eyes=", "").split(";", false):
		var parts: PackedStringArray = eye.split(":")

		await _shoot(parts[1].split_floats(","), output + "_%s.png" % parts[0])

	get_tree().quit()


func _shoot(numbers: PackedFloat64Array, path: String) -> void:
	_camera.look_at_from_position(
		_origin + Vector3(numbers[0], numbers[2], -numbers[1]),
		_origin + Vector3(numbers[3], numbers[5], -numbers[4])
	)

	for _frame in SETTLE_FRAMES:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw

	print(
		(
			"SHOT %s draws=%d triangles=%d"
			% [
				path.get_file(),
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
				),
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
				)
			]
		)
	)
	get_viewport().get_texture().get_image().save_png(path)


func _field() -> MeshInstance3D:
	var field: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var grass: StandardMaterial3D = StandardMaterial3D.new()

	grass.albedo_color = Color(0.3, 0.5, 0.2)
	plane.size = Vector2(900.0, 900.0)
	plane.material = grass
	field.mesh = plane
	field.position.y = -0.7

	return field


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return fallback
