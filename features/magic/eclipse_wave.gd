class_name EclipseWave
extends Node3D
## Fire travels along the very plane that cuts the scenery and the creatures.
## The path and cinders outlive the sword when the last stroke emptied the bar.

enum Part { SHEET, CURTAIN_UP, CURTAIN_DOWN, LANCE }

const LOOK: Shader = preload("res://art/shaders/eclipse_wave.gdshader")
## Of each stroke (BlackFireHit.Stroke): how long the front takes to the end of its way, from which
## moment the fire dies and how long that takes (s), and how far behind the front it reaches (m).
const TIMES: Array[Vector4] = [
	Vector4.ZERO,
	Vector4(0.36, 0.42, 0.7, 14.0),
	Vector4(0.44, 0.4, 0.6, 4.0),
	Vector4(0.7, 0.62, 0.8, 15.0)
]
const ASH_SECONDS: float = 2.6
## How thick the crescent is and how high it burns out of the plane of the cut (m), lying and
## standing.
const LYING: Vector2 = Vector2(0.62, 0.95)
const STANDING: Vector2 = Vector2(0.8, 0.8)

static var _sheet: PlaneMesh

var _parts: Array[MeshInstance3D] = []
var _pools: Array[BlackFire] = []
## How far along the way each of them is (0 to 1).
var _reached: PackedFloat32Array = []
## The fire the front of the blow sheds on its way.
var _front: BlackFire = BlackFire.new(BlackFire.Kind.BLADE)
var _length: float = 1.0
var _times: Vector4 = TIMES[1]
var _seconds: float = 0.0


func _init() -> void:
	if _sheet == null:
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = LOOK
		paint.set_shader_parameter(&"fire", BlackFire.FIRE)
		_sheet = PlaneMesh.new()
		_sheet.material = paint
		_sheet.size = Vector2.ONE
		_sheet.subdivide_width = 28
		_sheet.subdivide_depth = 6

	for part: Part in Part.values():
		var fin: MeshInstance3D = MeshInstance3D.new()

		fin.mesh = _sheet
		fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The shader lays it in metres along the way of the blow.
		fin.custom_aabb = AABB(Vector3(-7.0, -7.0, -7.0), Vector3(14.0, 14.0, 44.0))
		fin.set_instance_shader_parameter(&"part", part)
		_parts.append(fin)
		add_child(fin)

	add_child(_front)
	_front.stoke(0.0)
	set_process(false)


func release(spell: QuickSpell, hit: BlackFireHit) -> void:
	var is_thrust: bool = hit.stroke == BlackFireHit.Stroke.THRUST
	var is_tall: bool = hit.stroke == BlackFireHit.Stroke.SUNDER
	var half: float = hit.half_width + hit.radius
	var shape: Vector2 = STANDING if is_tall else LYING

	top_level = true
	spell.add_child(self)
	global_transform = Transform3D(
		Basis(-hit.side_axis(), hit.blade_plane().normal, hit.direction), hit.origin
	)
	_length = hit.length
	_times = TIMES[hit.stroke]

	for part: Part in Part.values():
		_parts[part].visible = (part == Part.LANCE) == is_thrust
		_parts[part].set_instance_shader_parameter(
			&"form", Vector4(half, _length, shape.x, shape.y)
		)
		_parts[part].set_instance_shader_parameter(&"tail", _times.w)

	# The fire of a level cut climbs; under it there is only the ground.
	if hit.stroke == BlackFireHit.Stroke.CRESCENT:
		_parts[Part.CURTAIN_DOWN].set_instance_shader_parameter(
			&"form", Vector4(half, _length, shape.x, shape.y * 0.35)
		)

	_front.rotation.z = PI * 0.5
	_front.spread_over(half * 1.6, 0.6 if is_thrust else 0.8)
	_front.stoke(1.4)

	if not is_thrust:
		_scorch(spell, hit)

	if is_tall:
		_monochrome()

	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_seconds += delta

	var way: float = clampf(_seconds / _times.x, 0.0, 1.0)
	var gone: float = clampf((_seconds - _times.y) / _times.z, 0.0, 1.0)
	# It leaves the sword at speed and slows a little: it has to be seen going by.
	var at: float = _length * way * (1.35 - 0.35 * way)

	_front.position.z = at
	_light_pools(at)

	if way >= 1.0:
		_front.stoke(0.0)

	for part in _parts:
		part.set_instance_shader_parameter(&"front", at)
		part.set_instance_shader_parameter(&"gone", gone)

		if gone >= 1.0:
			part.visible = false

	if _seconds >= ASH_SECONDS:
		queue_free()


## The ground catches as the front goes over it.
func _light_pools(at: float) -> void:
	var left: float = smoothstep(0.0, 0.55, ASH_SECONDS - _seconds)

	for index in _pools.size():
		_pools[index].stoke(left if at >= _length * _reached[index] else 0.0)


func _scorch(spell: QuickSpell, hit: BlackFireHit) -> void:
	var marks: WildsSpellMarks
	var end: Vector3 = hit.origin + hit.direction * hit.length
	var wide: bool = hit.stroke == BlackFireHit.Stroke.CRESCENT

	for node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if node is WildsSpellMarks:
			marks = node
			break

	if wide and marks != null:
		marks.open_groove(hit.origin, end, hit.half_width)

	for index in 9:
		var point: Vector3 = hit.origin.lerp(end, (index + 1) * 0.1)
		var spot: Vector3
		var pool: BlackFire

		if wide:
			point += hit.side_axis() * sin(index * 2.4) * hit.half_width * 0.79

		spot = Destruction.ground_under(point, 2.5, spell)

		if not spot.is_finite():
			continue

		pool = BlackFire.new(BlackFire.Kind.GROUND)
		pool.top_level = true
		add_child(pool)
		pool.global_position = spot + Vector3.UP * 0.05
		pool.resize(0.95 if wide else 1.05)
		_pools.append(pool)
		_reached.append((index + 1) * 0.1)

		if wide and marks != null:
			marks.ignite(spot, 1.22, spell.caster())


## Reuse the world's single-sample grading pass, below the HUD. Hide as soon as
## colour returns. No global environment or time scale to restore on scene exit.
func _monochrome() -> void:
	var canvas: CanvasLayer = CanvasLayer.new()
	var screen: ColorRect = ColorRect.new()
	var grade: ShaderMaterial = ShaderMaterial.new()
	var fade: Tween = create_tween()

	canvas.layer = SpellGrade.GRADE_LAYER
	add_child(canvas)
	grade.shader = SpellGrade.SHADER
	grade.set_shader_parameter(&"charge_keep", 0.0)
	grade.set_shader_parameter(&"charge_tint", Vector3.ONE)
	grade.set_shader_parameter(&"highlight_keep", 0.0)
	grade.set_shader_parameter(&"warm_keep", 0.0)
	grade.set_shader_parameter(&"charge_amount", 1.0)
	screen.material = grade
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.tween_interval(0.77)
	fade.tween_property(grade, "shader_parameter/charge_amount", 0.0, 0.53)
	fade.tween_callback(canvas.queue_free)
