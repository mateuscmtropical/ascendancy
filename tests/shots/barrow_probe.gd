extends Node3D
## Sonda da Old Barrow sozinha num chão liso, para olhar pose e encaixe sem montar o andar.
## Argumentos (depois de --): --shot-out=<png> --views=<nome:relógio,x,y,z,alvo x,alvo y,alvo z;...>
## (relógio em segundos desde o nascer do sol do primeiro dia; olho e alvo no tronco dela).

const DAY_SECONDS: float = 1440.0
const SETTLE_FRAMES: int = 6
const SKY_COLOR: Color = Color(0.62, 0.78, 0.95)
const GROUND_COLOR: Color = Color(0.36, 0.55, 0.2)

var _clock: float = 0.0
var _barrow: OldBarrow
var _camera: Camera3D = Camera3D.new()
var _listener: Node3D = Node3D.new()
var _ground: MeshInstance3D = MeshInstance3D.new()


func _ready() -> void:
	_light_up()
	add_child(_camera)
	add_child(_listener)
	_camera.far = 3000.0
	_camera.make_current()
	_barrow = OldBarrow.new(WildsTrails.of_floor(1, Wilds.DEFAULT_SEED), DAY_SECONDS)
	_barrow.clock = func() -> float: return _clock
	_barrow.ground = func(_x: float, _z: float) -> float: return 0.0
	_barrow.listener = _listener
	add_child(_barrow)
	_run.call_deferred()


func _run() -> void:
	for view in _argument("--views=").split(";", false):
		var parts: PackedStringArray = view.split(":")

		await _shoot(parts[1].split_floats(","), parts[0])

	get_tree().quit()


func _shoot(numbers: PackedFloat64Array, shot_name: String) -> void:
	var hull: Transform3D
	var eye: Vector3

	_clock = numbers[0]
	_barrow.settle()
	hull = Transform3D(
		Basis(Vector3.UP, _barrow.body.hull.rotation.y), _barrow.body.hull.global_position
	)
	hull.origin.y = 0.0
	eye = hull * Vector3(numbers[1], numbers[2], numbers[3])
	_ground.global_position = hull.origin
	_listener.global_position = eye
	_camera.look_at_from_position(eye, hull * Vector3(numbers[4], numbers[5], numbers[6]))

	for _frame in SETTLE_FRAMES:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw

	get_viewport().get_texture().get_image().save_png(
		"%s_%s.png" % [_argument("--shot-out=").trim_suffix(".png"), shot_name]
	)
	print("SHOT ", shot_name)


func _light_up() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var sky: WorldEnvironment = WorldEnvironment.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var grass: StandardMaterial3D = StandardMaterial3D.new()

	sun.rotation = Vector3(-0.8, 0.7, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = SKY_COLOR
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = SKY_COLOR
	sky.environment.ambient_light_energy = 0.6
	add_child(sky)
	grass.albedo_color = GROUND_COLOR
	plane.size = Vector2.ONE * 2000.0
	plane.material = grass
	_ground.mesh = plane
	add_child(_ground)


func _argument(prefix: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return ""
