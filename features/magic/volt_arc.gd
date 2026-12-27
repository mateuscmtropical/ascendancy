class_name VoltArc
extends MeshInstance3D
## A short leader, a second path inside its envelope, then cooling fragments.
## All strands and sparks share one surface. Positions are local to the palm.

const SHADER: Shader = preload("res://art/shaders/volt_arc.gdshader")
const FIELD = preload("res://features/magic/volt_field.gd")
const LIFE: float = 0.52
const CHANNEL: float = 0.24
const STEPS: int = 22

var _field: FIELD
var _lines: ImmediateMesh = ImmediateMesh.new()
var _size: float = 1.0
var _swing: int = 0
var _span: Vector3
var _contact: bool
var _charge_time: float = 0.0
var _elapsed: float = 0.0
var _last_step: int = 0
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

	arc._field = FIELD.new()
	arc.add_child(arc._field)
	arc._span = Vector3.BACK
	arc._draw_arc()
	return arc


static func flash(
	host: Node, start: Vector3, end: Vector3, contact: bool, size: float = 1.0, swing: int = 0
) -> void:
	var arc: VoltArc = _build()

	arc._span = end - start
	arc._contact = contact
	arc._size = size
	arc._swing = swing
	arc._light.light_color = Color(0.055, 0.40, 1.0)
	arc._light.omni_range = 4.6 * sqrt(size)
	arc._light.position = arc._span if contact else Vector3.ZERO
	host.get_tree().root.add_child(arc)
	arc.add_to_group(&"volt_active")
	arc.global_position = start
	if size >= 1.0 and swing != 3:
		var field: FIELD = FIELD.new()
		field.top_level = true
		host.add_child(field)
		field.global_position = end if contact else start
		field.scatter(-arc._span if contact else arc._span, size, contact)
		if contact:
			var palm: FIELD = FIELD.new()
			arc.add_child(palm)
			palm.scatter(Vector3.ZERO, 0.63, false)
			var flash_light: OmniLight3D = OmniLight3D.new()
			flash_light.light_color = Color(0.08, 0.44, 1.0)
			flash_light.omni_range = 3.8
			flash_light.light_energy = size * 4.5
			arc.add_child(flash_light)
			arc.create_tween().tween_property(flash_light, "light_energy", 0.0, 0.16)
	arc._draw_arc()
	arc.set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= LIFE:
		queue_free()
		return
	# The path changes at 24 Hz. Keep the moving tips at 48 Hz even on fast displays.
	var step: int = int(_elapsed * 48.0)
	if step != _last_step:
		_last_step = step
		_draw_arc()


func _draw_arc() -> void:
	var fade: float = 1.0 - _elapsed / LIFE
	var strength: float = 1.0 - smoothstep(0.08, CHANNEL, _elapsed)
	var side: Vector3 = _span.cross(Vector3.UP).normalized()

	if side.is_zero_approx():
		side = Vector3.RIGHT
	_light.light_energy = _size * (strength * 6.8 + fade * 0.6)
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if _contact:
		_random.seed = 234 + int(_elapsed / 0.061)
		_crown(_span, side, Vector3.UP, _size * 0.55, fade)
	if _contact and _elapsed > 0.12:
		_random.seed = int(_elapsed * 15.0)
		for i in 3:
			var axis: Vector3 = side.rotated(Vector3.UP, i * TAU / 3 + _elapsed * 4)
			_filament(_span, _span + axis * _size * 0.87 + Vector3.UP * _noise(), 0.15, fade)
	if strength > 0.0:
		_random.seed = 173 + int(_elapsed / 0.042)
		_channel(side, side.cross(_span).normalized(), strength)
	_random.seed = 501
	_sparks(Vector3.ZERO, 7, 0.42, fade)
	if _contact:
		_sparks(_span, 25, 1.12 * _size, fade)
	_lines.surface_end()


func _channel(side: Vector3, up: Vector3, strength: float) -> void:
	var previous: Vector3 = Vector3.ZERO
	var width: float = minf(0.27, _span.length() * 0.09)
	var offset: Vector3 = Vector3.ZERO

	var paths: Array[Vector3] = [
		up * 4.6 - side * 3.6, up * 3.5 + side * 4.5, up * 6.3, Vector3.ZERO
	]
	var sweep: Vector3 = paths[_swing]
	for index in range(1, STEPS + 1):
		var share: float = float(index) / STEPS
		var noise: Vector3 = side * _noise() + up * _noise()
		offset = (offset * 0.54 + noise * width) * sin(PI * share)
		# Bow to the casting side so the shoulder cannot hide the full arc.
		var bow: float = width * sin(PI * pow(share, 0.7))
		var point: Vector3 = _span * share + offset + sweep * bow
		var taper: float = (1.0 if _contact else 1.0 - share) * (0.42 + 0.58 * strength)
		_segment(previous, point, 0.34 * taper * _size, strength)
		if index % 4 == 2:
			var fork: Vector3 = point + noise * width * 3.3 + _span * 0.11
			_filament(point, fork, 0.112, strength)
			if _swing == 3:
				_filament(fork, fork + side * _noise() * 1.35 + Vector3.DOWN, 0.13, strength)
			var elbow: Vector3 = point + _span * 0.045 + noise * width * 1.9
			_segment(point, elbow, 0.119 * _size, strength)
			_segment(elbow, elbow + _span * 0.06 - up * width * 0.45, 0.049 * _size, strength * 0.8)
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


## A moving broken corona and short leaders running back up the casting arm.
func coil(feet: Vector3, front: Vector3, level: int, held: float) -> void:
	var side: Vector3 = front.cross(Vector3.UP).normalized()
	var chest: Vector3 = feet - global_position + Vector3.UP * 1.32
	var radius: float = 0.26 + level * 0.09
	var time: float = _charge_time
	_field.gather(time, chest, level)
	_charge_time += get_process_delta_time()

	_random.seed = int(time * 24.0)
	_light.light_color = Color(0.065, 0.43, 1.0)
	_light.omni_range = 3.0 + level * 0.46
	_light.light_energy = 2.0 + level * 1.45 + 0.45 * sin(time * 24)
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_crown(Vector3.ZERO, side, Vector3.UP, radius, 0.94)
	for index in 25:
		var angle: float = index * TAU / 25.0 + time * 6.0
		var ray: Vector3 = side * cos(angle) + Vector3.UP * sin(angle)
		var point: Vector3 = ray * radius * (1.18 + 0.17 * _noise()) + front * _noise() * 0.12
		_segment(point, point + ray * 0.065, 0.05, 0.9)
	_filament(Vector3.ZERO, chest - side * 0.25, 0.08)
	_filament(-side * radius, side * radius, 0.085)
	_filament(chest - front * 0.24 - side * 0.26, chest - front * 0.24 + side * 0.26, 0.1)
	_filament(chest - side * 0.25, chest - Vector3.UP * 0.7 + side * 0.23, 0.12)
	if level > 0:
		for i in level + 1:
			var phase: float = time * 5.0 + TAU * i / (level + 1)
			var radial: Vector3 = side * cos(phase) + front * sin(phase)
			var root: Vector3 = chest + radial * (0.7 + level * 0.14)
			var tip: Vector3 = root + Vector3.UP * (0.12 + 0.38 * sin(phase * 3.0))
			_filament(root - Vector3.UP * 0.68, tip, 0.115, 0.78)
			_filament(tip, Vector3.ZERO, 0.105, 0.65)
	if level >= 2:
		_crown(chest - Vector3.UP * 0.4, side, front, 0.74, 0.85)
	if level >= 3:
		_crown(chest - Vector3.UP * 1.24, side, front, 1.04, 0.95)
		var axis: Vector3 = side * cos(time * 4.0) + front * sin(time * 4.0)
		_filament(chest - Vector3.UP * 1.24 + axis, Vector3.ZERO, 0.16)
		_filament(chest - Vector3.UP * 1.24 - axis, Vector3.ZERO, 0.16)
	_light.light_energy += minf(held, 1.0)
	_lines.surface_end()


func _filament(start: Vector3, end: Vector3, jitter: float, fade: float = 1.0) -> void:
	var previous: Vector3 = start
	for index in range(1, 9):
		var point: Vector3 = start.lerp(end, index / 8.0)
		point += Vector3(_noise(), _noise(), _noise()) * jitter
		_segment(previous, point, 0.078, 0.9 * fade)
		previous = point


func _crown(center: Vector3, right: Vector3, up: Vector3, radius: float, fade: float) -> void:
	var previous: Vector3 = center + right * radius
	for index in range(1, 27):
		var angle: float = index * TAU / 26.0
		var ray: Vector3 = right * cos(angle) + up * sin(angle)
		var point: Vector3 = center + ray * radius * (1.0 + _noise() * 0.21)
		if index % 7 != 0:
			_segment(previous, point, 0.09 * fade, fade)
		previous = point
