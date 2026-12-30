class_name SunShafts
extends "res://features/sky/screen_effect.gd"
## Raios de sol: do ponto da tela onde está o sol saem feixes por entre árvores, casas e serras.
## Cada quadradinho de 2 x 2 pontos anda até o sol pela profundidade já desenhada e conta quanto
## de céu aberto acha no caminho. Só com o sol perto da tela; mais fortes na hora dourada.
## Desligado, ou com o sol nas costas, não custa nada.

## Força a pino e na hora dourada, e a cor de cada uma.
const NOON_STRENGTH: float = 0.16
const GOLDEN_STRENGTH: float = 0.68
const NOON_COLOR: Color = Color(1.0, 0.95, 0.82)
const GOLDEN_COLOR: Color = Color(1.0, 0.74, 0.46)
## Até onde para fora da tela o sol ainda manda raios (em alturas de tela).
const OFF_SCREEN_REACH: float = 0.6
const SHADER: String = """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depths;
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D target;
layout(push_constant, std430) uniform Params {
	vec4 sun;
	vec4 color;
	vec2 size;
	vec2 unused;
} params;

const int STEPS = 22;
const float SKY = 0.000001;

// sun: xy = o sol na tela (0 a 1), z = quanto da tela ele alcança, w = largura por altura.
void main() {
	ivec2 corner = ivec2(gl_GlobalInvocationID.xy) * 2;

	if (any(greaterThanEqual(corner, ivec2(params.size)))) {
		return;
	}

	vec2 uv = (vec2(corner) + 1.0) / params.size;
	vec2 toward = params.sun.xy - uv;
	float away = length(toward * vec2(params.sun.w, 1.0));
	float falloff = 1.0 - smoothstep(0.0, params.sun.z, away);

	if (falloff <= 0.0) {
		return;
	}

	float grain = fract(52.9829189 * fract(dot(vec2(corner), vec2(0.06711056, 0.00583715))));
	float open = 0.0;
	float total = 0.0;

	for (int i = 0; i < STEPS; i++) {
		float share = (float(i) + grain) / float(STEPS);
		vec2 at = uv + toward * share;
		float weight = 0.35 + 0.65 * share;

		total += weight;

		// Fora da tela não se sabe: conta como meio aberto.
		if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)))) {
			open += weight * 0.5;
		} else {
			open += weight * step(texelFetch(depths, ivec2(at * params.size), 0).r, SKY);
		}
	}

	open /= total;

	// Os feixes: faixas largas em volta do sol, presas ao rumo e não ao tempo.
	float turn = atan(toward.y, toward.x * params.sun.w);
	float beams = sin(turn * 7.0 + 0.6) * sin(turn * 16.0 + 2.1) + 0.3 * sin(turn * 27.0);

	open = open * open * pow(falloff, 1.4) * mix(0.6, 1.2, smoothstep(-0.9, 0.9, beams));

	for (int index = 0; index < 4; index++) {
		ivec2 pixel = corner + ivec2(index & 1, index >> 1);

		if (any(greaterThanEqual(pixel, ivec2(params.size)))) {
			continue;
		}

		// O céu já tem o clarão do sol: nele os raios quase não somam.
		float room = texelFetch(depths, pixel, 0).r <= SKY ? 0.2 : 1.0;
		vec4 color = imageLoad(target, pixel);

		imageStore(target, pixel, vec4(color.rgb + params.color.rgb * open * room, color.a));
	}
}
"""

static var _shared: SunShafts

## Para onde fica o sol, no mundo, e quanto dele chega (0 de noite, com a lua ou debaixo da terra).
var toward_sun: Vector3 = Vector3.UP
var sun_share: float = 0.0


func _init() -> void:
	access_resolved_color = true
	access_resolved_depth = true
	enabled = false
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT


## O mesmo no jogo todo: o menu liga e desliga, e o WorldCompositor o põe no mundo.
static func shared() -> SunShafts:
	if _shared == null:
		_shared = SunShafts.new()

	return _shared


static func set_on(is_on: bool) -> void:
	shared().enabled = is_on


static func is_on() -> bool:
	return shared().enabled


## O sol na tela (0 a 1, y para baixo) e, em z, 1 com ele à frente da câmera (0 atrás dela).
static func spot_of(projection: Projection, camera: Basis, toward: Vector3) -> Vector3:
	var seen: Vector3 = camera.inverse() * toward

	if seen.z >= -0.05:
		return Vector3.ZERO

	var x: float = (seen.x * projection.x.x / -seen.z - projection.z.x) * 0.5 + 0.5
	var y: float = (seen.y * projection.y.y / -seen.z - projection.z.y) * 0.5 + 0.5

	return Vector3(x, y, 1.0)


## Quanto dos raios sobra com o sol em spot: some aos poucos quando ele sai da tela.
static func share_at(spot: Vector3, aspect: float) -> float:
	var outside: Vector2 = (Vector2(spot.x - 0.5, spot.y - 0.5).abs() - Vector2(0.5, 0.5)).max(
		Vector2.ZERO
	)

	return (
		spot.z
		* clampf(1.0 - (outside * Vector2(aspect, 1.0)).length() / OFF_SCREEN_REACH, 0.0, 1.0)
	)


func _render_callback(_type: int, data: RenderData) -> void:
	var buffers: RenderSceneBuffersRD = data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene: RenderSceneData = data.get_render_scene_data()

	# O shader fica pronto mesmo sem sol (RenderPrimer): senão compilava com quem joga já andando.
	if buffers == null or not _is_built(SHADER) or sun_share <= 0.0:
		return

	var size: Vector2i = buffers.get_internal_size()

	if size.x == 0 or size.y == 0:
		return

	var aspect: float = float(size.x) / size.y
	var spot: Vector3 = spot_of(
		scene.get_cam_projection(), scene.get_cam_transform().basis, toward_sun
	)
	var golden: float = SkyPalette.golden_amount_for(toward_sun.y)
	var strength: float = (
		lerpf(NOON_STRENGTH, GOLDEN_STRENGTH, golden) * sun_share * share_at(spot, aspect)
	)
	var tint: Color = NOON_COLOR.lerp(GOLDEN_COLOR, golden).srgb_to_linear() * strength

	if strength <= 0.001:
		return

	var numbers: PackedFloat32Array = [
		spot.x, spot.y, 1.1, aspect, tint.r, tint.g, tint.b, 0.0, size.x, size.y, 0.0, 0.0
	]

	@warning_ignore("integer_division")
	_dispatch(
		(size + Vector2i.ONE) / 2,
		[buffers.get_depth_layer(0)],
		buffers.get_color_layer(0),
		numbers.to_byte_array()
	)
