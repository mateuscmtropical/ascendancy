extends Node3D
## Vitrine de peças de cenário e de itens, uma por foto, na luz do jogo e no chão de terra, para
## comparar antes e depois da mesma câmera. Argumentos (depois de --): --shot-out=<png> (vira
## <nome>_<peça>.png) e --models=<peça;peça...>, cada uma <caminho em art/> ou, num kit de muitas
## peças, <caminho em art/>:<nó>. [--from=x,y,z] é o lado de onde a câmera olha (Godot, frente +Z),
## [--fill=1.0] quanto da foto a peça enche, [--time-of-day=0.36].
## Imprime os triângulos e as superfícies de cada peça.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SETTLE_FRAMES: int = 24
const GROUND: String = "res://art/town/textures/T_FarmSoil_BaseColor.png"
## O olho nunca desce abaixo disto (metros), nem para um item do tamanho de um dedo.
const LOWEST_EYE: float = 0.05

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	$DayNight.set_time_of_day(_argument("--time-of-day=", "0.36").to_float())
	add_child(_field())
	_run.call_deferred()


func _run() -> void:
	var output: String = _argument("--shot-out=", "user://prop.png").trim_suffix(".png")

	for wanted in _argument("--models=", "").split(";", false):
		var shown: Node3D = _piece_of(wanted)

		add_child(shown)
		await _shoot(shown, "%s_%s.png" % [output, wanted.get_file().replace(":", "_")])
		shown.free()

	get_tree().quit()


## O modelo inteiro, ou uma peça só de um kit, vestida com os materiais da masmorra.
func _piece_of(wanted: String) -> Node3D:
	var path: String = "res://art/" + wanted.get_slice(":", 0)

	if not ":" in wanted:
		return (load(path) as PackedScene).instantiate()

	var piece: MeshInstance3D = MeshInstance3D.new()

	piece.mesh = DungeonKit.of(path).mesh_of(wanted.get_slice(":", 1))

	return piece


func _shoot(shown: Node3D, path: String) -> void:
	var box: AABB = _box_of(shown)
	var from: PackedFloat64Array = _argument("--from=", "0.6,0.34,1.0").split_floats(",")
	var side: Vector3 = Vector3(from[0], from[1], from[2]).normalized()
	var reach: float = box.size.length() * 0.5 / tan(deg_to_rad(_camera.fov * 0.5))
	var eye: Vector3

	# Um item sem pé (centrado na origem) fica pousado no chão.
	if box.position.y < -0.35 * box.size.y:
		shown.position.y -= box.position.y
		box = _box_of(shown)

	eye = box.get_center() + side * reach / _argument("--fill=", "1.0").to_float()
	eye.y = maxf(eye.y, LOWEST_EYE)
	_camera.near = minf(0.05, reach * 0.1)
	_camera.look_at_from_position(eye, box.get_center())

	for _frame in SETTLE_FRAMES:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT %s %s size=%.2v" % [path.get_file(), _count(shown), box.size])


func _box_of(shown: Node3D) -> AABB:
	var box: AABB = AABB()

	for mesh in _meshes_of(shown):
		var placed: AABB = mesh.global_transform * mesh.get_aabb()

		box = placed if not box.has_volume() else box.merge(placed)

	return box


func _count(shown: Node3D) -> String:
	var triangles: int = 0
	var surfaces: int = 0

	for shape in _meshes_of(shown):
		surfaces += shape.mesh.get_surface_count()
		@warning_ignore("integer_division")
		triangles += shape.mesh.get_faces().size() / 3

	return "triangles=%d surfaces=%d" % [triangles, surfaces]


func _meshes_of(shown: Node3D) -> Array:
	var found: Array = shown.find_children("*", "MeshInstance3D", true, false)

	return found + [shown] if shown is MeshInstance3D else found


func _field() -> MeshInstance3D:
	var field: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var earth: StandardMaterial3D = StandardMaterial3D.new()

	earth.albedo_texture = load(GROUND)
	earth.uv1_triplanar = true
	earth.uv1_scale = Vector3.ONE * 0.4
	plane.size = Vector2(200.0, 200.0)
	plane.material = earth
	field.mesh = plane

	return field


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return fallback
