class_name IronSurge
extends MeshInstance3D
## A água desenha a área que o ferro já atingiu. Uma superfície para a crista,
## os espigões e o borrifo. As gotas continuam em voo durante a parada do golpe.

const SURF: Color = Color(0.40, 1.39, 1.46, 0.94)
const DEEP: Color = Color(0.035, 0.26, 0.39, 0.29)
const BRASS: Color = Color(1.5, 0.81, 0.32, 0.96)
const STEEL: Color = Color(0.06, 0.16, 0.23, 0.98)
const LIFE: float = 0.81
const DROPS: int = 72

var _wash: ImmediateMesh = ImmediateMesh.new()
var _age: float = 0.0
var _plunge: bool
var _jets: PackedVector3Array = []
var _starts: PackedVector3Array = []


func _init() -> void:
	var surface: StandardMaterial3D = StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.vertex_color_use_as_albedo = true
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.no_depth_test = false
	material_override = surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	mesh = _wash


func burst(point: Vector3, forward: Vector3, plunge: bool) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1581
	_plunge = plunge
	global_position = point + Vector3.UP * 0.035
	global_basis = Basis.looking_at(forward, Vector3.UP, true)

	for i in DROPS:
		var side: float = rng.randf_range(-1.0, 1.0)
		var radial: Vector3 = Vector3.BACK.rotated(Vector3.UP, side * PI)
		var start: Vector3 = _root(side) * rng.randf_range(0.3, 1.0)
		var jet: Vector3 = radial * rng.randf_range(0.6, 2.9)
		jet.y = rng.randf_range(1.2, 6.65)
		_jets.append(jet)
		_starts.append(start)

	_draw()


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return

	_draw()


func _root(side: float) -> Vector3:
	if _plunge:
		return Vector3.BACK.rotated(Vector3.UP, side * PI) * 0.91

	return Vector3(side * TidewakeMove.FAN_HALF_WIDTH * 1.42, 0.0, 0.44 - side * side * 0.58)


func _draw() -> void:
	_wash.clear_surfaces()
	_wash.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# Laços quebrados em alturas diferentes, para ler de frente e de cima.
	for j in 3:
		var t: float = clampf((_age - 0.058 * j) / 0.54, 0.0, 1.0)
		var radius: float = (1.0 - pow(1.0 - t, 3.0)) * (1.52 - j * 0.19)
		var width: float = (1.0 - t) * (0.21 if j == 0 else 0.067)

		if t > 0.0 and t < 1.0:
			_wave(radius, width, j, t)

	var count: int = 9 if _plunge else 7
	for i in count:
		var side: float = 2.0 * float(i) / (count if _plunge else count - 1) - 1.0
		var behind: float = _age - 0.069 * absf(side)
		var rise: float = smoothstep(-0.015, 0.105, behind)
		var fall: float = smoothstep(0.16, 0.52 + 0.047 * sin(4.0 * i), behind)
		var height: float = (rise - fall) * (1.23 + 0.38 * cos(4.2 * i))
		if height > 0.02:
			_spire(_root(side), height, i)

	for i in _jets.size():
		_drop(i)

	_wash.surface_end()


func _wave(radius: float, width: float, band: int, t: float) -> void:
	var outer: Color = SURF if band != 1 else BRASS
	var inner: Color = DEEP
	outer.a *= 1.0 - t
	inner.a *= 1.0 - t

	for i in 48:
		if (i + band * 3) % 13 == 0:
			continue
		var a: float = TAU * (i / 48.0 + t * 0.21 + band * 0.15)
		var b: float = a + TAU / 48.0
		var u: Vector3 = Vector3.BACK.rotated(Vector3.UP, a)
		var v: Vector3 = Vector3.BACK.rotated(Vector3.UP, b)
		var high: Vector3 = u * radius + Vector3.UP * width * (1.1 + 0.6 * sin(7.0 * a))
		var end: Vector3 = v * radius + Vector3.UP * width * (1.1 + 0.6 * sin(7.0 * b))
		var low: Vector3 = u * (radius - width)
		var tail: Vector3 = v * (radius - width)
		_triangle(low, high, end, inner, outer, outer)
		_triangle(low, end, tail, inner, outer, inner)


func _spire(root: Vector3, height: float, index: int) -> void:
	var base: Vector3 = root - Vector3.UP * 0.055
	var tip: Vector3 = root + (Vector3.UP + root * 0.25) * height
	var shoulder: Vector3 = base.lerp(tip, 0.31)
	var width: float = minf(0.116, height * 0.115)
	var gold: Color = BRASS if index % 3 == 0 else SURF

	for face in 4:
		var a: float = face * PI * 0.5 + index
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, a) * width
		var next: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, a + PI * 0.5) * width
		var light: Color = STEEL if face % 2 == 0 else Color(0.2, 0.56, 0.64)
		var rim: Vector3 = shoulder + side * 1.04
		_triangle(shoulder + side, shoulder + next, tip, light, light, SURF)
		_triangle(shoulder + side, shoulder + next, base, light, light, DEEP)
		_triangle(rim, rim + next * 0.17, tip, gold, gold, SURF)


func _drop(i: int) -> void:
	var t: float = _age - fmod(i * 0.039, 0.155)
	if t < 0.0:
		return

	var velocity: Vector3 = _jets[i] + Vector3.DOWN * (17.0 * t)
	var p: Vector3 = _starts[i] + (_jets[i] + velocity) * (0.5 * t)
	if p.y < 0.0:
		return

	var tail: Vector3 = p - velocity * 0.025
	var bright: Color = BRASS if i % 4 == 0 else SURF
	var w: float = (1.0 - smoothstep(0.28, LIFE, _age)) * (0.008 + (i % 3) * 0.004)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		_triangle(p + axis * w, p - axis * w, tail, bright, bright, DEEP)


func _triangle(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_wash.surface_set_color(ca)
	_wash.surface_add_vertex(a)
	_wash.surface_set_color(cb)
	_wash.surface_add_vertex(b)
	_wash.surface_set_color(cc)
	_wash.surface_add_vertex(c)
