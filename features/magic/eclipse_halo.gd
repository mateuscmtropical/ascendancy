class_name EclipseHalo
extends MeshInstance3D
## The black sun that opens behind who holds Eclipse (eclipse_halo.gdshader). The world keeps its
## colours: it goes black and white under the third charge alone (EclipseWave), as the owner asked.

const LOOK: Shader = preload("res://art/shaders/eclipse_halo.gdshader")
const SIZE: float = 3.4

static var _sheet: PlaneMesh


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


## How open it is; more than 1 flares.
func open(sun: float) -> void:
	visible = sun > 0.004
	set_instance_shader_parameter(&"share", clampf(sun, 0.0, 2.0))
