class_name KnightMark
extends MeshInstance3D
## A cut of the forsworn knight left burning for an instant (KnightWake): crossed on the floor
## where he slams, crossed in the air where he springs away from it, a wave along the floor under
## his lying turn, a thread of light through what he lunges at. It lights nothing and hurts nobody;
## it frees itself. Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_wake.gdshader")
const PROGRESS: StringName = &"progress"

## By colour.
static var _looks: Dictionary[Color, ShaderMaterial] = {}


## Leaves one at `place` (its plane is the floor of that place, the cuts along its z), `size` metres
## wide and long. `parts` is how strong the cuts are, how strong the wave is and how open the cross.
static func leave(
	from: Node, place: Transform3D, size: Vector2, seconds: float, parts: Vector3, color: Color
) -> KnightMark:
	var mark: KnightMark = KnightMark.new()
	var plane: PlaneMesh = PlaneMesh.new()

	if not _looks.has(color):
		_looks[color] = ShaderMaterial.new()
		_looks[color].shader = LOOK
		_looks[color].set_shader_parameter(&"power", color)

	plane.size = size
	mark.mesh = plane
	mark.material_override = _looks[color]
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.top_level = true
	from.add_child(mark)
	mark.global_transform = place
	mark.set_instance_shader_parameter(&"cuts", parts.x)
	mark.set_instance_shader_parameter(&"wave_glow", parts.y)
	mark.set_instance_shader_parameter(&"half_angle", parts.z)
	mark._burn_out(seconds)

	return mark


func _burn_out(seconds: float) -> void:
	var burning: Tween = create_tween()

	burning.tween_method(_show_progress, 0.0, 1.0, seconds)
	burning.tween_callback(queue_free)


func _show_progress(progress: float) -> void:
	set_instance_shader_parameter(PROGRESS, progress)
