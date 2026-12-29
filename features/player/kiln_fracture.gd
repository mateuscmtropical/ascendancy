class_name KilnFracture
extends MeshInstance3D
## A fenda começa no contato e corre pelo chão. A segunda leva de carvão
## pula dos veios já acesos. Só desenho, sem outra consulta de acerto.

const LIFE: float = 0.67
const HEAT: Color = Color(2.35, 1.31, 0.36, 1.0)
const FIRE: Color = Color(1.22, 0.16, 0.012, 0.87)
const CHAR: Color = Color(0.063, 0.028, 0.021, 0.93)
const STEPS: int = 5
const ARMS: int = 7
const CHIPS: int = 62
const GRAVITY: float = 17.0

var _drawn: ImmediateMesh = ImmediateMesh.new()
var _roots: PackedVector3Array = []
var _speeds: PackedVector3Array = []
var _time: float = 0.0


func _init() -> void:
	var coal: StandardMaterial3D = StandardMaterial3D.new()
	coal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coal.vertex_color_use_as_albedo = true
	coal.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = coal
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	mesh = _drawn


func open_seam(point: Vector3, forward: Vector3, normal: Vector3, heavy: bool) -> void:
	global_position = point + normal * 0.027
	global_basis = Basis.looking_at(forward.slide(normal).normalized(), normal, true)
	scale = Vector3.ONE * (1.0 if heavy else 0.66)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2471
	for arm in ARMS:
		var p: Vector3 = Vector3.ZERO
		var angle: float = TAU * arm / ARMS
		for step in STEPS:
			var extent: float = rng.randf_range(0.12, 0.26)
			var turn: float = angle + rng.randf_range(-0.56, 0.56)
			p += Vector3.BACK.rotated(Vector3.UP, turn) * extent
			_roots.append(p)
	for i in CHIPS:
		var speed: Vector3 = Vector3.BACK.rotated(Vector3.UP, rng.randf_range(-PI, PI))
		speed *= rng.randf_range(0.6, 2.7)
		speed.y = rng.randf_range(1.4, 5.9)
		_speeds.append(speed)
	_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _time >= LIFE:
		queue_free()
		return
	_redraw()


func _redraw() -> void:
	_drawn.clear_surfaces()
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var fade: float = 1.0 - smoothstep(0.18, LIFE, _time)
	for arm in ARMS:
		var start: Vector3 = Vector3.ZERO
		for step in STEPS:
			var extent: float = smoothstep(-0.038, 0.04, _time - 0.028 * step)
			if extent <= 0.0:
				break
			var end: Vector3 = start.lerp(_roots[arm * STEPS + step], extent)
			var w: float = (0.058 - 0.009 * step) * fade
			var side: Vector3 = (end - start).cross(Vector3.UP).normalized() * w
			var rim: Color = CHAR.lerp(FIRE, fade)
			var hot: Color = FIRE.lerp(HEAT, fade)
			_strip(start, end, side, hot, rim)
			_strip(start, end, -side, hot, rim)
			start = end

	for i in CHIPS:
		_chip(i, fade)
	_drawn.surface_end()


func _strip(a: Vector3, b: Vector3, side: Vector3, hot: Color, rim: Color) -> void:
	var crest: Vector3 = Vector3.UP * side.length() * 0.93
	_triangle(a - side, a + crest, b + crest, rim, hot, hot)
	_triangle(a - side, b + crest, b - side * 0.69, rim, hot, rim)


func _chip(i: int, fade: float) -> void:
	var late: bool = i % 3 == 0
	var age: float = _time - (0.14 if late else 0.0)
	if age < 0.0:
		return
	var v: Vector3 = _speeds[i]
	var p: Vector3 = v * age + Vector3.DOWN * (GRAVITY * age * age * 0.5)
	if p.y < 0.0:
		return
	if late:
		p += _roots[i % _roots.size()]
	var tail: Vector3 = p - (v + Vector3.DOWN * (GRAVITY * age)) * 0.033
	var w: float = (0.012 + 0.005 * (i % 4)) * fade
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var a: Vector3 = p + axis * w
		var b: Vector3 = p - axis * w
		if late:
			_triangle(a, b, tail, CHAR, FIRE, CHAR)
			_triangle(a, b, p + (p - tail) * 0.44, CHAR, CHAR, FIRE)
		else:
			_triangle(a, b, tail, HEAT, HEAT, FIRE)


func _triangle(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_drawn.surface_set_color(ca)
	_drawn.surface_add_vertex(a)
	_drawn.surface_set_color(cb)
	_drawn.surface_add_vertex(b)
	_drawn.surface_set_color(cc)
	_drawn.surface_add_vertex(c)
