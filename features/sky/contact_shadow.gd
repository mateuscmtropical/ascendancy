class_name ContactShadow
extends "res://features/sky/screen_effect.gd"
## Sombra de contato do sol e da lua (P63): a sombra do motor começa um pouco longe do que a faz, e
## a coisa parece flutuar. Aqui cada ponto da tela anda um palmo na direção da luz, pela
## profundidade já desenhada; se topa com algo, escurece. Só perto da câmera, onde se nota.
## Desligado não custa nada. Não há no Godot 4.7; se o jogo subir para o 4.8, usar o dele.

## Quanto da luz some no contato, com a luz a pino. Número do Claude.
const STRENGTH: float = 0.45
const SHADER: String = """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depths;
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D target;
layout(push_constant, std430) uniform Params {
	vec4 lens;
	vec4 light;
	vec2 size;
	vec2 planes;
} params;

const int STEPS = 20;
const float FADE_BEGIN = 18.0;
const float FADE_END = 32.0;
const float SKY = 0.000001;

// lens: escala e desvio da lente; planes: os dois termos da profundidade.
vec3 spot_at(vec2 uv, float depth) {
	float away = params.planes.y / (depth + params.planes.x);

	return vec3((uv * 2.0 - 1.0 + params.lens.zw) * away / params.lens.xy, -away);
}

float away_at(vec2 uv) {
	float depth = texelFetch(depths, ivec2(uv * params.size), 0).r;

	return params.planes.y / (depth + params.planes.x);
}

vec3 seen_at(ivec2 pixel) {
	return spot_at((vec2(pixel) + 0.5) / params.size, texelFetch(depths, pixel, 0).r);
}

// De cada lado, o vizinho de profundidade mais parecida: a beira de uma coisa não entorta a face.
vec3 slope_at(ivec2 pixel, ivec2 way, vec3 here) {
	vec3 ahead = seen_at(pixel + way) - here;
	vec3 behind = here - seen_at(pixel - way);

	return abs(ahead.z) < abs(behind.z) ? ahead : behind;
}

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);

	if (any(greaterThanEqual(pixel, ivec2(params.size) - 1)) || any(lessThan(pixel, ivec2(1)))) {
		return;
	}

	float depth = texelFetch(depths, pixel, 0).r;

	if (depth <= SKY) {
		return;
	}

	vec3 here = seen_at(pixel);
	float away = -here.z;

	if (away >= FADE_END) {
		return;
	}

	vec3 across = slope_at(pixel, ivec2(1, 0), here);
	vec3 down = slope_at(pixel, ivec2(0, 1), here);
	vec3 face = normalize(cross(down, across));

	face *= sign(dot(face, -here));

	float facing = dot(face, params.light.xyz);

	// De costas para a luz, o motor já deixou escuro.
	if (facing <= 0.02) {
		return;
	}

	float reach = 0.16 + 0.018 * away;
	float thick = 0.12 + 0.02 * away;
	float slack = 0.004 + 0.0022 * away;
	float grain = fract(52.9829189 * fract(dot(vec2(pixel), vec2(0.06711056, 0.00583715))));
	vec3 start = here + face * slack;
	float shade = 0.0;

	for (int i = 0; i < STEPS; i++) {
		float share = (float(i) + 0.3 + 0.7 * grain) / float(STEPS);
		vec3 at = start + params.light.xyz * reach * share;
		vec2 uv = (at.xy * params.lens.xy / -at.z - params.lens.zw) * 0.5 + 0.5;

		if (at.z >= -0.05 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
			break;
		}

		float behind = -at.z - away_at(uv);

		if (behind > slack && behind < thick) {
			shade = 1.0 - share * share;
			break;
		}
	}

	shade *= params.light.w * smoothstep(0.02, 0.25, facing);
	shade *= 1.0 - smoothstep(FADE_BEGIN, FADE_END, away);

	if (shade > 0.0) {
		vec4 color = imageLoad(target, pixel);

		imageStore(target, pixel, vec4(color.rgb * (1.0 - shade), color.a));
	}
}
"""

static var _shared: ContactShadow

## Para onde fica a luz, no mundo, e quanto dela chega (0 sem sol nem lua).
var toward_light: Vector3 = Vector3.UP
var light_share: float = 0.0


func _init() -> void:
	access_resolved_color = true
	access_resolved_depth = true
	enabled = false
	follow_msaa(false)


## O mesmo no jogo todo: o menu liga e desliga, e o WorldCompositor o põe no mundo.
static func shared() -> ContactShadow:
	if _shared == null:
		_shared = ContactShadow.new()

	return _shared


static func set_on(is_on: bool) -> void:
	shared().enabled = is_on


static func is_on() -> bool:
	return shared().enabled


## Antes da água e da fumaça, para não as escurecer; com MSAA a imagem só fica pronta depois delas.
func follow_msaa(is_msaa: bool) -> void:
	effect_callback_type = (
		EFFECT_CALLBACK_TYPE_POST_TRANSPARENT if is_msaa else EFFECT_CALLBACK_TYPE_POST_OPAQUE
	)


## A lente, a luz no espaço da câmera e as medidas da imagem, como o shader as lê.
static func numbers_of(
	size: Vector2i, projection: Projection, camera: Basis, toward: Vector3, strength: float
) -> PackedFloat32Array:
	var light: Vector3 = (camera.inverse() * toward).normalized()

	return [
		projection.x.x,
		projection.y.y,
		projection.z.x,
		projection.z.y,
		light.x,
		light.y,
		light.z,
		strength,
		size.x,
		size.y,
		projection.z.z,
		projection.w.z,
	]


func _render_callback(_type: int, data: RenderData) -> void:
	var buffers: RenderSceneBuffersRD = data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene: RenderSceneData = data.get_render_scene_data()

	if buffers == null or not _is_built(SHADER) or light_share <= 0.0:
		return

	var size: Vector2i = buffers.get_internal_size()

	if size.x == 0 or size.y == 0:
		return

	var numbers: PackedFloat32Array = numbers_of(
		size,
		scene.get_cam_projection(),
		scene.get_cam_transform().basis,
		toward_light,
		STRENGTH * light_share
	)

	_dispatch(
		size, [buffers.get_depth_layer(0)], buffers.get_color_layer(0), numbers.to_byte_array()
	)
