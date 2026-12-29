class_name EclipseBlade
extends Node3D
## The sword of black fire: a straight katana with no metal in it, only fire that keeps the shape of
## one (black_blade.gdshader). The origin is the grip. +Y runs up the blade, +X to its edge.

const TIP: float = 1.28
const LOOK: Shader = preload("res://art/shaders/black_blade.gdshader")
## How far the way of the blade blows the fire back (per m/s), and how fast it gives in to it.
const DRAG: float = 0.3
const GIVES: float = 14.0
## Where on the blade its way is measured (m from the grip).
const MIDDLE: float = 0.7

static var _sheet: PlaneMesh

var fire: BlackFire = BlackFire.new(BlackFire.Kind.BLADE)

var _flame: MeshInstance3D = MeshInstance3D.new()
var _blown: Vector3 = Vector3.UP
var _was_at: Vector3 = Vector3.INF


func _init() -> void:
	if _sheet == null:
		_sheet = _lay()

	_flame.mesh = _sheet
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The sheet is laid by the shader round the blade, whatever way the eye is.
	_flame.custom_aabb = AABB(Vector3(-1.0, -0.6, -1.0), Vector3(2.0, 2.6, 2.0))
	add_child(_flame)
	add_child(fire)


func _process(delta: float) -> void:
	var here: Vector3 = to_global(Vector3.UP * MIDDLE)
	var way: Vector3 = Vector3.ZERO

	if _was_at.is_finite() and delta > 0.0:
		way = (here - _was_at) / delta

	_was_at = here
	_blown = _blown.lerp((Vector3.UP - way * DRAG).limit_length(1.0), 1.0 - exp(-GIVES * delta))
	_flame.set_instance_shader_parameter(&"blown", _blown)


func form(length_share: float, heat: float) -> void:
	visible = length_share > 0.01
	scale = Vector3(1.0, maxf(length_share, 0.001), 1.0)
	_flame.set_instance_shader_parameter(&"heat", clampf(heat, 0.0, 1.0))
	fire.stoke(length_share * (0.84 + heat * 0.73))


static func _lay() -> PlaneMesh:
	var sheet: PlaneMesh = PlaneMesh.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = LOOK
	look.render_priority = 2
	look.set_shader_parameter(&"noise", BlackFire.NOISE)
	look.set_shader_parameter(&"fire", BlackFire.FIRE)
	look.set_shader_parameter(&"reach", TIP)
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2.ONE
	sheet.material = look

	return sheet
