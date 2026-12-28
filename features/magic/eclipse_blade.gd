class_name EclipseBlade
extends Node3D
## A fluted blade of obsidian, two hooked quillons, a pointed counterweight. The origin
## is the grip. +Y runs down the edge, +X across the bevel.

const TIP: float = 1.38
const STEEL: Shader = preload("res://art/shaders/eclipse_steel.gdshader")
# Each section is center X, height, half-width, half-depth (m).
const BLADE: PackedVector4Array = [
	Vector4(0, -0.29, 0.002, 0.002),
	Vector4(0, -0.22, 0.055, 0.045),
	Vector4(0, -0.16, 0.026, 0.023),
	Vector4(0, 0.1, 0.024, 0.023),
	Vector4(0, 0.17, 0.082, 0.055),
	Vector4(0, 0.24, 0.051, 0.042),
	Vector4(0, 0.35, 0.107, 0.043),
	Vector4(0, 0.4, 0.082, 0.038),
	Vector4(0, 1.13, 0.056, 0.026),
	Vector4(0, TIP, 0.001, 0.001)
]
const HORN: PackedVector4Array = [
	Vector4(0, 0.08, 0.016, 0.014),
	Vector4(0.087, 0.13, 0.068, 0.033),
	Vector4(0.14, 0.174, 0.056, 0.03),
	Vector4(0.181, 0.24, 0.036, 0.022),
	Vector4(0.196, 0.3, 0.022, 0.013),
	Vector4(0.19, 0.39, 0.001, 0.001)
]

static var _forged: ArrayMesh

var _steel: MeshInstance3D = MeshInstance3D.new()
var _fire: BlackFire = BlackFire.new(BlackFire.Kind.BLADE)


func _init() -> void:
	if _forged == null:
		_forged = _forge()

	_steel.mesh = _forged
	_steel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_steel)
	add_child(_fire)


func form(length_share: float, heat: float) -> void:
	visible = length_share > 0.01
	scale = Vector3(1.0, maxf(length_share, 0.001), 1.0)
	_steel.set_instance_shader_parameter(&"charge", heat)
	_fire.stoke(length_share * (0.84 + heat * 0.73))


static func _forge() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = STEEL
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(look)
	_facet(surface, BLADE, 1.0)
	_facet(surface, HORN, 1.0)
	_facet(surface, HORN, -1.0)
	surface.generate_normals()
	surface.index()

	return surface.commit()


static func _facet(surface: SurfaceTool, sections: PackedVector4Array, side: float) -> void:
	const CORNERS: PackedInt32Array = [0, 1, 2, 2, 1, 3]
	for index in (sections.size() - 1) * 24:
		@warning_ignore("integer_division")
		var row: int = index / 24
		@warning_ignore("integer_division")
		var face: int = index / 6 % 4
		var corner: int = CORNERS[index % 6]
		var section: Vector4 = sections[row + (corner >> 1)]
		var angle: float = (face + corner % 2) * PI * 0.5

		surface.set_uv(Vector2(cos(angle), section.y))
		surface.add_vertex(
			Vector3(side * (section.x + section.z * cos(angle)), section.y, section.w * sin(angle))
		)
