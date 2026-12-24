class_name GlasshavenKite
extends Node3D
## A pipa da menina da ponta quebrada do aqueduto: um losango de duas cores com rabo de fitas, num
## fio que vai da mão dela ao vento. Vê-se da estrada antes do portão: chama o olho para o caminho
## de cima. Números do Claude.

## A mão da menina e o meio do passeio da pipa (nó da rua).
const HAND: Vector3 = Vector3(42.2, 20.45, 3.1)
const SKY: Vector3 = Vector3(56.0, 33.0, 22.0)
const SWAY: Vector3 = Vector3(3.2, 2.0, 1.6)
const RATE: Vector3 = Vector3(0.41, 0.67, 0.29)
const SIZE: Vector2 = Vector2(1.5, 2.1)
## A menina some a 130 m (PlaceCrew.NEAR): o fio some antes dela; a pipa fica, chamando o olho.
const LINE_SEEN: float = 120.0
## Daqui para longe o balanço dela não se vê, e ela para.
const SEEN_FROM: float = 420.0
const BOW: Array[Vector3] = [
	Vector3.ZERO,
	Vector3(-0.2, 0.09, 0.0),
	Vector3(-0.2, -0.09, 0.0),
	Vector3.ZERO,
	Vector3(0.2, 0.09, 0.0),
	Vector3(0.2, -0.09, 0.0),
]
const TAIL_KNOTS: int = 7
const LINE_STEPS: int = 14
const WINE: Color = Color("a23b4c")
const OCHRE: Color = Color("e5b14e")
const CORD: Color = Color("efe6d0")

var _clock: float = 0.0
var _sail: MeshInstance3D = MeshInstance3D.new()
var _line: MeshInstance3D = MeshInstance3D.new()
var _drawn: ImmediateMesh = ImmediateMesh.new()
var _paint: StandardMaterial3D = StandardMaterial3D.new()


func _init() -> void:
	name = "Kite"
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.roughness = 1.0
	_sail.mesh = _sail_mesh()
	_line.mesh = _drawn
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.visibility_range_end = LINE_SEEN
	_line.custom_aabb = AABB(HAND - Vector3.ONE * 6.0, SKY - HAND + Vector3.ONE * 12.0)
	add_child(_sail)
	add_child(_line)
	fly(0.0)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()

	_clock += delta

	if camera != null and camera.global_position.distance_to(to_global(SKY)) < SEEN_FROM:
		fly(_clock)


func fly(clock: float) -> void:
	var sway: Vector3 = Vector3(sin(clock * RATE.x), sin(clock * RATE.y), cos(clock * RATE.z))
	var here: Vector3 = SKY + sway * SWAY

	_sail.position = here
	_sail.basis = Basis.looking_at(HAND - here, Vector3.UP).rotated(
		(HAND - here).normalized(), 0.35 * sway.x
	)
	_draw_line(here, clock)


func _draw_line(kite: Vector3, clock: float) -> void:
	var foot: Vector3 = kite - _sail.basis.y * SIZE.y * 0.5

	_drawn.clear_surfaces()
	_drawn.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _paint)
	_drawn.surface_set_color(CORD)

	for step in LINE_STEPS + 1:
		var share: float = float(step) / LINE_STEPS

		_drawn.surface_add_vertex(HAND.lerp(kite, share) + Vector3.DOWN * 1.4 * sin(share * PI))

	_drawn.surface_end()
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)

	for knot in TAIL_KNOTS:
		_draw_bow(foot, knot, clock)

	_drawn.surface_end()


func _draw_bow(foot: Vector3, knot: int, clock: float) -> void:
	var drop: float = 0.45 * (knot + 1)
	var at: Vector3 = (
		foot
		+ Vector3(0.35 * sin(clock * 2.6 - knot * 0.8) * (0.3 + knot * 0.12), -drop, drop * 0.25)
	)

	_drawn.surface_set_color(OCHRE if knot % 2 == 0 else WINE)

	for corner in BOW:
		_drawn.surface_add_vertex(at + corner)


func _sail_mesh() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var top: Vector3 = Vector3(0.0, SIZE.y * 0.36, 0.0)
	var foot: Vector3 = Vector3(0.0, -SIZE.y * 0.64, 0.0)
	var middle: Vector3 = Vector3(0.0, 0.0, 0.12)

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for side: float in [-1.0, 1.0]:
		var tip: Vector3 = Vector3(SIZE.x * 0.5 * side, 0.0, 0.0)

		_add(tool, [top, tip, middle], WINE if side < 0.0 else OCHRE)
		_add(tool, [foot, tip, middle], OCHRE if side < 0.0 else WINE)

	tool.generate_normals()
	tool.set_material(_paint)

	return tool.commit()


func _add(tool: SurfaceTool, corners: Array[Vector3], color: Color) -> void:
	for corner in corners:
		tool.set_color(color)
		tool.add_vertex(corner)
