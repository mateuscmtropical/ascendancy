class_name BlackInk
extends MeshInstance3D
## The strokes of ink of the black sword: long strips that leave the back of who holds it and wind
## out and round, behind and beside him. The path is fixed; the shader makes the fire run on it.

const SHADER: Shader = preload("res://art/shaders/black_fire.gdshader")
const STROKES: int = 12
const STEPS: int = 48
## Half the width of a stroke, from the thinnest to the thickest (m).
const WIDTH: Vector2 = Vector2(0.05, 0.15)
## How far round him a stroke may come, from his back (share of half a turn): never in front.
const ROUND: float = 0.6

static var _woven: ArrayMesh


func _init() -> void:
	if _woven == null:
		_woven = _weave()

	mesh = _woven
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.8


static func _weave() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = SHADER
	look.set_shader_parameter(&"noise", BlackFire.NOISE)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(look)

	for index in STROKES:
		_stroke(surface, index)

	return surface.commit()


static func _stroke(surface: SurfaceTool, index: int) -> void:
	var phase: float = index * 2.39996
	var width: float = lerpf(WIDTH.x, WIDTH.y, 0.5 + 0.5 * sin(phase * 4.0))
	var first: int = index * (STEPS + 1) * 2

	for step in (STEPS + 1) * 2:
		var edge: int = step % 2
		var t: float = float(step - edge) / (STEPS * 2)
		var point: Vector3 = _path(index, t)

		surface.set_uv(Vector2(edge, t))
		surface.set_uv2(Vector2(phase, width))
		surface.set_normal(point.direction_to(_path(index, t + 0.01)))
		surface.add_vertex(point)

		if step >= 2:
			for corner: int in [-2, -1, 0]:
				surface.add_index(first + step + corner)


## Out of the back, away and round to one side; the high ones curl over, the low ones sweep the
## ground.
static func _path(index: int, t: float) -> Vector3:
	var phase: float = index * 2.39996
	var side: float = -1.0 if index % 2 == 0 else 1.0
	var level: float = index / float(STROKES - 1)
	var turn: float = PI * (1.0 + side * (0.08 + t * ROUND * (0.75 + 0.25 * sin(phase))))
	var far: float = 0.2 + (1.15 + 0.4 * sin(phase * 3.0)) * pow(t, 0.75)
	var high: float = (
		lerpf(0.25, 1.35, level)
		+ sin(t * PI * 1.3 + phase) * 0.3 * t
		+ t * lerpf(-0.15, 0.85, level)
	)

	return Vector3(sin(turn) * far, maxf(high, 0.1), cos(turn) * far)
