class_name SpellRibbon
extends MeshInstance3D
## The ribbon of light behind what a spell throws (StarDart, MagicArrow): the last points it went
## by, two vertices each, opened to the camera by the shader. It lives in the world, not in who
## carries it.

const SHADER: Shader = preload("res://art/shaders/spell_ribbon.gdshader")

static var _look: ShaderMaterial

## How wide it is (m) and how many points it keeps.
var width: float = 0.5
var length: int = 22

var _trace: PackedVector3Array = []


func _init(color: Color = Color.WHITE) -> void:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = SHADER

	mesh = ImmediateMesh.new()
	top_level = true
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_instance_shader_parameter(&"tint", color)


func _ready() -> void:
	if top_level:
		global_transform = Transform3D.IDENTITY

	_draw()


## Starts over from these points.
func begin(points: PackedVector3Array) -> void:
	_trace = points
	_draw()


func follow(point: Vector3) -> void:
	_trace.append(point)

	if _trace.size() > length:
		_trace.remove_at(0)

	_draw()


## The oldest point it still keeps, or otherwise.
func tail(otherwise: Vector3) -> Vector3:
	return _trace[0] if not _trace.is_empty() else otherwise


func fade(share: float) -> void:
	set_instance_shader_parameter(&"fade", share)


## NORMAL is the way of the ribbon there.
func _draw() -> void:
	var strip: ImmediateMesh = mesh as ImmediateMesh
	var last: int = _trace.size() - 1

	strip.clear_surfaces()

	if last < 1:
		return

	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	strip.surface_set_uv2(Vector2(width, 0.0))
	for spot in last + 1:
		var point: Vector3 = _trace[spot]
		var way: Vector3 = _trace[mini(spot + 1, last)] - _trace[maxi(spot - 1, 0)]
		var along: float = float(spot) / last

		strip.surface_set_normal(way.normalized())
		strip.surface_set_uv(Vector2(0.0, along))
		strip.surface_add_vertex(point)
		strip.surface_set_uv(Vector2(1.0, along))
		strip.surface_add_vertex(point)

	strip.surface_end()
