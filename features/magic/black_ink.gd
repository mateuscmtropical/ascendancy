class_name BlackInk
extends MeshInstance3D
## The great strokes of black fire round who holds the sword: arcs that leave his body low, go out,
## climb and curl over him. They stand behind him whatever side the eye is on, and are laid there by
## the shader (black_fire.gdshader), which also makes each one run out and be gone.

const SHADER: Shader = preload("res://art/shaders/black_fire.gdshader")
const STROKES: int = 5
const STEPS: int = 56
## Half the width of a stroke, from the thinnest to the thickest (m).
const WIDTH: Vector2 = Vector2(0.018, 0.055)
## How long a stroke is, from the shortest to the longest (m), and how much it bends (rad).
const LENGTH: Vector2 = Vector2(1.0, 2.0)
const BEND: Vector2 = Vector2(1.5, 2.9)
const DRAG: float = 0.16
const GIVES: float = 6.0

static var _woven: ArrayMesh

var _blown: Vector3 = Vector3.UP
var _was_at: Vector3 = Vector3.INF


func _init() -> void:
	if _woven == null:
		_woven = _weave()

	mesh = _woven
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 4.5, 6.0))


func _process(delta: float) -> void:
	var way: Vector3 = Vector3.ZERO

	if _was_at.is_finite() and delta > 0.0:
		way = (global_position - _was_at) / delta

	_was_at = global_position
	_blown = _blown.lerp((Vector3.UP - way * DRAG).limit_length(1.4), 1.0 - exp(-GIVES * delta))
	set_instance_shader_parameter(&"blown", _blown)


static func _weave() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = SHADER
	look.render_priority = -1
	look.set_shader_parameter(&"noise", BlackFire.NOISE)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(look)

	for index in STROKES:
		_stroke(surface, index)

	return surface.commit()


## x to one side of him and y up, on the sheet; z is how far behind the others it goes.
static func _stroke(surface: SurfaceTool, index: int) -> void:
	var phase: float = index * 2.39996
	var share: float = 0.5 + 0.5 * sin(phase * 4.0)
	var side: float = -1.0 if index % 2 == 0 else 1.0
	var level: float = index / float(STROKES - 1)
	var length: float = lerpf(LENGTH.y, LENGTH.x, level) * lerpf(0.8, 1.1, share)
	var bend: float = lerpf(BEND.x, BEND.y, 0.5 + 0.5 * sin(phase * 2.0))
	var heading: float = lerpf(-0.12, 0.8, level)
	var point: Vector3 = Vector3(side * 0.12, lerpf(0.3, 1.45, level), 0.02 * index)
	var first: int = index * (STEPS + 1) * 2

	for step in STEPS + 1:
		var t: float = step / float(STEPS)
		var turn: float = heading + bend * t * t
		var way: Vector3 = Vector3(side * cos(turn), sin(turn), 0.0)

		for edge in 2:
			surface.set_uv(Vector2(edge if side > 0.0 else 1 - edge, t))
			surface.set_uv2(Vector2(phase, lerpf(WIDTH.x, WIDTH.y, share * (1.0 - 0.4 * level))))
			surface.set_normal(way)
			surface.add_vertex(point)

		if step > 0:
			for corner: int in [-2, -1, 0, 0, -1, 1]:
				surface.add_index(first + step * 2 + corner)

		point += way * length / STEPS
