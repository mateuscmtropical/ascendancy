class_name EclipseHalo
extends MeshInstance3D
## The black sun that opens behind who holds Eclipse, and what it does to the day: the world loses
## its colour and its light while he is turned, and keeps some of that for as long as the sword is
## out. The sun is eclipse_halo.gdshader; the day, the grading pass the other spells use.

const LOOK: Shader = preload("res://art/shaders/eclipse_halo.gdshader")
const SIZE: float = 3.4
## What is left of the colour, and what the light turns to, of a world with no sun.
const KEEP: float = 0.1
const TINT: Vector3 = Vector3(0.52, 0.52, 0.58)

static var _sheet: PlaneMesh

var _canvas: CanvasLayer = CanvasLayer.new()
var _screen: ColorRect = ColorRect.new()
var _grade: ShaderMaterial = ShaderMaterial.new()


func _init() -> void:
	if _sheet == null:
		_sheet = PlaneMesh.new()
		_sheet.orientation = PlaneMesh.FACE_Z
		_sheet.size = Vector2.ONE
		_sheet.material = ShaderMaterial.new()
		(_sheet.material as ShaderMaterial).shader = LOOK
		(_sheet.material as ShaderMaterial).render_priority = -2
		(_sheet.material as ShaderMaterial).set_shader_parameter(&"noise", BlackFire.NOISE)

	mesh = _sheet
	scale = Vector3.ONE * SIZE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
	visible = false
	_canvas.layer = SpellGrade.GRADE_LAYER
	_canvas.visible = false
	add_child(_canvas)
	_grade.shader = SpellGrade.SHADER
	_grade.set_shader_parameter(&"charge_keep", KEEP)
	_grade.set_shader_parameter(&"charge_tint", TINT)
	_grade.set_shader_parameter(&"warm_keep", 0.0)
	_grade.set_shader_parameter(&"highlight_keep", 1.0)
	_grade.set_shader_parameter(&"highlight_from", 0.86)
	_screen.material = _grade
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## sun: how open it is, more than 1 flares. dusk: how much of the day it takes (0..1).
func open(sun: float, dusk: float) -> void:
	visible = sun > 0.004
	set_instance_shader_parameter(&"share", clampf(sun, 0.0, 2.0))
	_canvas.visible = dusk > 0.004
	_grade.set_shader_parameter(&"charge_amount", clampf(dusk, 0.0, 1.0))
