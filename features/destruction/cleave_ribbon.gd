class_name CleaveRibbon
extends MeshInstance3D
## A lâmina do corte riscado: uma fita só, com a forma exata do risco na tela, que voa da saída até
## o fim do corte (o dono via várias meias-luas iguais, uma por trecho, em vez de um corte no
## formato do desenho). Cada ponta do risco é um raio que sai do olho (CleaveSight); a fita, a
## depth metros do olho no rumo do corte, passa pelos raios nessa fundura, e assim continua do
## tamanho e da forma do risco visto da câmera, perto ou longe. O fio tem a espessura de lado na
## tela (de frente para o olho), com o núcleo claro e o halo azul do CleaveEffect, e se apaga no
## fim do voo. Só visual: os golpes são os trechos do CleaveSpell. Precisa estar na árvore antes de
## play e se apaga sozinha.

const CORE_COLOR: Color = Color(0.78, 1.0, 1.0)
const HALO_COLOR: Color = Color(0.1, 0.5, 1.0)
## Longe do olho o fio engrossa junto, para não sumir numa linha de um pixel.
const THICKNESS_DEPTH: float = 12.0
const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;

uniform vec4 core_color : source_color;
uniform vec4 halo_color : source_color;
uniform float fade = 1.0;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float core = smoothstep(0.35, 0.0, across);
	float halo = pow(max(1.0 - across, 0.0), 2.0);

	ALBEDO = (core_color.rgb * core + halo_color.rgb * halo) * fade;
}
"""

static var _shader: Shader

var _eye: Vector3
var _forward: Vector3
var _rays: Array[Vector3] = []
var _thickness: float = 0.3
var _material: ShaderMaterial = ShaderMaterial.new()
var _ribbon: ImmediateMesh = ImmediateMesh.new()


## Voa de start_depth a end_depth metros do olho (no rumo forward) em seconds.
func play(
	eye: Vector3,
	forward: Vector3,
	rays: Array[Vector3],
	depths: Vector2,
	seconds: float,
	thickness: float
) -> void:
	var tween: Tween = create_tween()

	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE

	_eye = eye
	_forward = forward.normalized()
	_rays = rays
	_thickness = thickness
	_material.shader = _shader
	_material.set_shader_parameter(&"core_color", CORE_COLOR)
	_material.set_shader_parameter(&"halo_color", HALO_COLOR)
	mesh = _ribbon
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	_draw_at(depths.x)
	tween.tween_method(_draw_at, depths.x, depths.y, seconds)
	(
		tween
		. parallel()
		. tween_method(_set_fade, 1.0, 0.0, seconds * CleaveEffect.SLASH_FADE_SHARE)
		. set_delay(seconds * (1.0 - CleaveEffect.SLASH_FADE_SHARE))
	)
	tween.tween_callback(queue_free)


## Pontos da fita a depth metros do olho: onde cada raio cruza essa fundura.
static func points_at(
	eye: Vector3, forward: Vector3, rays: Array[Vector3], depth: float
) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()

	for ray in rays:
		points.append(eye + ray * (depth / maxf(ray.dot(forward), 0.05)))

	return points


func _draw_at(depth: float) -> void:
	var points: PackedVector3Array = points_at(_eye, _forward, _rays, depth)
	var last: int = points.size() - 1

	_ribbon.clear_surfaces()

	if last < 1:
		return

	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for index in points.size():
		var along: Vector3 = points[mini(index + 1, last)] - points[maxi(index - 1, 0)]
		var to_eye: Vector3 = (_eye - points[index]).normalized()
		var side: Vector3 = (
			to_eye.cross(along).normalized() * _thickness * 0.5 * maxf(depth / THICKNESS_DEPTH, 1.0)
		)
		var u: float = float(index) / last

		_ribbon.surface_set_uv(Vector2(u, 0.0))
		_ribbon.surface_add_vertex(points[index] + side)
		_ribbon.surface_set_uv(Vector2(u, 1.0))
		_ribbon.surface_add_vertex(points[index] - side)

	_ribbon.surface_end()


func _set_fade(value: float) -> void:
	_material.set_shader_parameter(&"fade", value)
