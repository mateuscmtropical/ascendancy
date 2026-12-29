shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "res://art/shaders/bolt_facing.gdshaderinc"

// Raio de lava da explosão: uma faixa vertical (QuadMesh 1x1 dividido na altura; a escala x dá a
// meia largura, a y a altura) que gira no próprio eixo para encarar a câmera e desce do céu até o
// alvo como um relâmpago. Dobra em zigue-zague só para o lado (um tubo torcido virava fita vista de
// baixo) e troca de forma várias vezes por segundo; a lava escorre para baixo, miolo amarelo,
// meio laranja e borda vermelha que some num halo. strength acende e apaga o raio todo; white_hot
// (carga cheia, nos últimos quadros da queda) leva o raio a branco-quente de halo curto e dobra
// menor, um risco fino e brilhante que lê contra a cena magenta.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// Metros em que o pé do raio some contra o chão (sem corte seco na grama).
uniform float ground_fade = 2.5;
uniform vec3 edge_color : source_color = vec3(0.75, 0.08, 0.02);
uniform vec3 mid_color : source_color = vec3(1.0, 0.42, 0.04);
uniform vec3 core_color : source_color = vec3(1.0, 0.86, 0.42);
uniform float energy = 2.2;
uniform float flow_speed = 3.0;
// Quantas dobras o raio tem de cima a baixo, quanto (em meias larguras) e quantas trocas por segundo.
uniform float kinks = 9.0;
uniform float kink_size = 3.0;
uniform float kink_rate = 14.0;
// A faixa é halo vezes mais larga que o miolo. Strike.custom_aabb deve cobrir em X e Z
// até halo + kink_size * (1 + 0.3) = 6.9, em meias larguras do raio.
uniform float halo = 3.0;
uniform vec3 white_hot_color : source_color = vec3(1.0, 0.97, 0.9);
uniform float white_hot_energy = 5.0;
instance uniform float strength = 1.0;
instance uniform float white_hot = 0.0;

varying float height;

void vertex() {
	float shape = floor(TIME * kink_rate);
	float bend = texture(noise_texture, vec2(VERTEX.y * kinks * 0.3, shape * 0.137)).r - 0.5;
	float jitter = texture(noise_texture, vec2(VERTEX.y * kinks * 0.9 + 0.5, shape * 0.291)).r - 0.5;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 toward_camera = CAMERA_POSITION_WORLD - origin;
	vec3 side = bolt_side(toward_camera, INV_VIEW_MATRIX[0].xyz) * length(MODEL_MATRIX[0].xyz);
	float across;
	vec3 world;

	height = VERTEX.y + 0.5;
	// O pé fica no alvo; a dobra cresce para cima.
	across = VERTEX.x * 2.0 * halo + (bend + jitter * 0.3) * kink_size * 2.0 * smoothstep(0.0, 0.12, height) * (1.0 - white_hot * 0.6);
	world = origin + side * across + up * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// Câmera na origem do raio: não há normal de vista, mas o raio não recebe luz.
	NORMAL = dot(toward_camera, toward_camera) > 1e-8
		? normalize((VIEW_MATRIX * vec4(toward_camera, 0.0)).xyz) : vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// max: com MSAA a UV passa da beirada (dragon_aura.gdshader).
	float center = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);
	float core = clamp((center - 1.0 + 1.0 / halo) * halo, 0.0, 1.0);
	float lava = texture(noise_texture, vec2(UV.x * 1.5, height * 6.0 + TIME * flow_speed)).r;
	float fine = texture(noise_texture, vec2(UV.x * 4.0 + 0.3, height * 14.0 + TIME * flow_speed * 1.8)).r;
	float flame = clamp(lava * 0.7 + fine * 0.5, 0.0, 1.0);
	float heat = core * (0.55 + flame * 0.6);
	vec3 color = mix(edge_color, mid_color, smoothstep(0.1, 0.45, heat));
	float glow = pow(center, 3.0) * 0.45;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	float ground = smoothstep(0.0, ground_fade, VERTEX.z - scene.z / scene.w);

	ALBEDO = mix(color, core_color, smoothstep(0.55, 0.9, heat)) * energy;
	ALBEDO = mix(ALBEDO, white_hot_color * white_hot_energy, white_hot);
	ALPHA = max(smoothstep(0.0, 0.25, core), glow * (1.0 - white_hot * 0.7)) * ground * strength;
}
