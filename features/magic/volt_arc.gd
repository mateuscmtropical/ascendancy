class_name VoltArc
extends MeshInstance3D
## A short leader, a second path inside its envelope, then cooling fragments.
## All strands and sparks share one surface. Positions are local to the palm.

const SHADER: Shader = preload("res://art/shaders/volt_arc.gdshader")
const LIFE: float = 0.31
const CHANNEL: float = 0.18
const STEPS: int = 22

var _lines: ImmediateMesh = ImmediateMesh.new()
var _span: Vector3
var _contact: bool
var _elapsed: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _light: OmniLight3D = OmniLight3D.new()


static func _build() -> VoltArc:
	var arc: VoltArc = VoltArc.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = SHADER
	arc.mesh = arc._lines
	arc.material_override = look
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.add_child(arc._light)
	arc.set_process(false)
	return arc


static func sample() -> VoltArc:
	var arc: VoltArc = _build()

	arc._span = Vector3.BACK
	arc._draw_arc()
	return arc


static func flash(host: Node, start: Vector3, end: Vector3, contact: bool) -> void:
	var arc: VoltArc = _build()

	arc._span = end - start
	arc._contact = contact
	arc._light.light_color = Color(0.35, 0.62, 1.0)
	arc._light.omni_range = 1.65
	arc._light.position = arc._span if contact else Vector3.ZERO
	host.get_tree().root.add_child(arc)
	arc.global_position = start
	arc._draw_arc()
	arc.set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= LIFE:
		queue_free()
		return
	_draw_arc()


func _draw_arc() -> void:
	var fade: float = 1.0 - _elapsed / LIFE
	var strength: float = 1.0 - smoothstep(0.08, CHANNEL, _elapsed)
	var side: Vector3 = _span.cross(Vector3.UP).normalized()

	if side.is_zero_approx():
		side = Vector3.RIGHT
	_light.light_energy = strength * 1.8
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if strength > 0.0:
		_random.seed = 173 + int(_elapsed / 0.042)
		_channel(side, side.cross(_span).normalized(), strength)
	_random.seed = 501
	_sparks(Vector3.ZERO, 7, 0.42, fade)
	if _contact:
		_sparks(_span, 16, 0.86, fade)
	_lines.surface_end()


func _channel(side: Vector3, up: Vector3, strength: float) -> void:
	var previous: Vector3 = Vector3.ZERO
	var width: float = minf(0.21, _span.length() * 0.045)
	var offset: Vector3 = Vector3.ZERO

	for index in range(1, STEPS + 1):
		var share: float = float(index) / STEPS
		var noise: Vector3 = side * _noise() + up * _noise()
		offset = (offset * 0.54 + noise * width) * sin(PI * share)
		# Bow to the casting side so the shoulder cannot hide the full arc.
		var bow: float = width * 3.4 * sin(PI * pow(share, 0.7))
		var point: Vector3 = _span * share + offset - side * bow
		var taper: float = 1.0 if _contact else 1.0 - share
		_segment(previous, point, 0.139 * taper, strength)
		if index % 5 == 2:
			var elbow: Vector3 = point + _span * 0.045 + noise * width
			_segment(point, elbow, 0.060, strength * 0.7)
			_segment(elbow, elbow + _span * 0.06 - up * width * 0.45, 0.026, strength * 0.5)
		previous = point


func _sparks(origin: Vector3, count: int, size: float, fade: float) -> void:
	for index in count:
		var direction: Vector3 = Vector3(_noise(), _noise(), _noise()).normalized()
		var reach: Vector3 = direction * size * _random.randf_range(0.38, 1.0)
		var tip: Vector3 = origin + reach * (1.0 - 0.7 * fade * fade)
		tip.y -= _elapsed * _elapsed * 2.0
		_segment(tip - reach * 0.3 * fade, tip, 0.058 * fade, fade)


func _noise() -> float:
	return _random.randf_range(-1.0, 1.0)


func _segment(start: Vector3, end: Vector3, width: float, strength: float) -> void:
	var along: Vector3 = start.direction_to(end)
	var side: Vector3 = along.cross(Vector3.UP).normalized()

	if side.is_zero_approx():
		side = Vector3.RIGHT
	_lines.surface_set_color(Color(1, 1, 1, strength))
	_strip(start, end, side * width)
	_strip(start, end, along.cross(side) * width)


func _strip(start: Vector3, end: Vector3, side: Vector3) -> void:
	_vertex(start, side, -1.0)
	_vertex(end, side, -1.0)
	_vertex(end, side, 1.0)
	_vertex(start, side, -1.0)
	_vertex(end, side, 1.0)
	_vertex(start, side, 1.0)


func _vertex(point: Vector3, side: Vector3, sign_side: float) -> void:
	_lines.surface_set_uv(Vector2(sign_side, 0))
	_lines.surface_add_vertex(point + side * sign_side)
