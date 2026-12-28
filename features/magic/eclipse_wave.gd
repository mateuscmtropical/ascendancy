class_name EclipseWave
extends Node3D
## Fire travels along the very plane that cuts the scenery and the creatures.
## The path and cinders outlive the sword when the last stroke emptied the bar.

const LOOK: Shader = preload("res://art/shaders/eclipse_wave.gdshader")
const LIFE: float = 0.75
const ASH_SECONDS: float = 2.3

static var _sheet: PlaneMesh

var _fins: Array[MeshInstance3D] = []
var _pools: Array[BlackFire] = []
## The fire the front of the blow sheds on its way.
var _front: BlackFire = BlackFire.new(BlackFire.Kind.BLADE)
var _pace: float = 4.0
var _length: float = 1.0
var _seconds: float = 0.0


func _init() -> void:
	if _sheet == null:
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = LOOK
		paint.set_shader_parameter(&"noise", BlackFire.NOISE)
		_sheet = PlaneMesh.new()
		_sheet.material = paint
		_sheet.size = Vector2.ONE
		_sheet.subdivide_width = 24
		_sheet.subdivide_depth = 32

	for index in 2:
		var fin: MeshInstance3D = MeshInstance3D.new()

		fin.mesh = _sheet
		fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fin.extra_cull_margin = 1.0
		fin.set_instance_shader_parameter(&"fin", float(index))
		_fins.append(fin)
		add_child(fin)

	add_child(_front)
	_front.stoke(0.0)
	set_process(false)


func release(spell: QuickSpell, hit: BlackFireHit) -> void:
	var wide: bool = hit.stroke == BlackFireHit.Stroke.CRESCENT
	var tall: bool = hit.stroke == BlackFireHit.Stroke.SUNDER
	var width: float = 2.0 * (hit.half_width + hit.radius)
	var cross_width: float = width if wide else hit.radius * 2.4

	top_level = true
	spell.add_child(self)
	global_transform = Transform3D(
		Basis(-hit.side_axis(), hit.blade_plane().normal, hit.direction), hit.origin
	)
	_fins[0].scale = Vector3(width, 1.0, hit.length)
	_fins[1].rotation.z = 0.06 if wide else PI * 0.5
	_fins[1].scale = Vector3(cross_width, 1.0, hit.length)

	_length = hit.length
	_pace = 2.8 if tall else 4.0
	_front.rotation.z = PI * 0.5
	_front.spread_over(width * 0.85, 0.8 if wide or tall else 0.6)
	_front.stoke(1.4)

	for fin in _fins:
		fin.set_instance_shader_parameter(&"stroke", float(hit.stroke))

	if wide or tall:
		_scorch(spell, hit)

	if tall:
		_monochrome()

	set_process(true)


func _process(delta: float) -> void:
	_seconds += delta

	_front.position.z = _length * minf(_seconds / LIFE * _pace, 1.0)

	if _seconds * _pace > LIFE * 1.1:
		_front.stoke(0.0)

	for fin in _fins:
		if fin.visible:
			fin.set_instance_shader_parameter(&"age", _seconds / LIFE)
			fin.visible = _seconds < LIFE

	if _seconds > ASH_SECONDS - 0.55:
		for fire in _pools:
			fire.stoke(smoothstep(0.0, 0.55, ASH_SECONDS - _seconds))

	if _seconds >= ASH_SECONDS:
		queue_free()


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
		pool.resize(1.28 if wide else 1.65)
		_pools.append(pool)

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
