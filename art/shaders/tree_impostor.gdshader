shader_type spatial;
render_mode cull_disabled;

// Impostores de arvores distantes (265 m a 2,8 km): billboard cilindrico travado no eixo Y do
// mundo (nunca usa o vetor up da camera), gira so em Y alinhado a direita horizontal da camera.
// Escolhe a celula da especie no atlas (INSTANCE_CUSTOM.x), varia levemente o tom
// (INSTANCE_CUSTOM.y), espelha metade das arvores (INSTANCE_CUSTOM.z) e carrega o desvio de altura
// entre o terreno exato e a superficie triangular do WildsHorizon (INSTANCE_CUSTOM.w): dentro do
// furo dos pedacos carregados usa a altura exata; fora dele assenta exatamente na malha do
// horizonte. Entra e sai em dither Bayer 4x4 e recebe luz do sol e nevoa atmosferica da cena.

#include "res://art/shaders/dither.gdshaderinc"
#include "res://art/shaders/gloom.gdshaderinc"

uniform sampler2D albedo_atlas : source_color, repeat_disable, filter_linear_mipmap;
global uniform float night_glow;
uniform float atlas_columns = 4.0;
uniform float atlas_rows = 4.0;
uniform float fade_in_start = 265.0;
uniform float fade_in_end = 310.0;
uniform float fade_out_start = 2450.0;
uniform float fade_out_end = 2800.0;
uniform vec3 hole_center = vec3(0.0);
uniform float hole_radius = 0.0;
uniform float alpha_cut = 0.48;
// Mesma resposta de luz wrap + translucidez de foliage_canopy.gdshader (sem salto no crossfade).
uniform vec3 warm_sun_tint = vec3(1.16, 1.12, 0.76);
uniform vec3 backlight_tint = vec3(1.32, 1.38, 0.56);
uniform float translucency_strength : hint_range(0.0, 1.5) = 0.72;
// Névoa azul-lilás de altitude casada com wilds_ground_color.gdshaderinc.
uniform vec3 haze_day_color : source_color = vec3(0.58, 0.67, 0.88);
uniform vec3 haze_deep_color : source_color = vec3(0.34, 0.45, 0.72);
uniform vec3 haze_night_color : source_color = vec3(0.03, 0.045, 0.09);
uniform float haze_start = 180.0;
uniform float haze_full = 2200.0;
uniform float haze_valley_height = 18.0;
uniform float haze_peak_height = 140.0;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.5;

varying vec2 atlas_uv;
varying float distance_fade;
varying float mip_alpha_boost;
varying vec3 shade_tint;
varying vec3 haze_color;
varying float haze_amount;


void vertex() {
	vec3 foot_world = MODEL_MATRIX[3].xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	float from_hole = distance(foot_world.xz, hole_center.xz);
	float on_horizon = step(hole_radius, from_hole);
	vec3 seated_foot = vec3(foot_world.x, foot_world.y + INSTANCE_CUSTOM.w * on_horizon, foot_world.z);
	float camera_distance = length(CAMERA_POSITION_WORLD - seated_foot);
	// Billboard cilindrico puro: eixo Y travado na vertical do mundo (0, 1, 0) e eixo X horizontal.
	vec2 right_xz = INV_VIEW_MATRIX[0].xz;
	float right_length = max(length(right_xz), 0.001);
	vec3 right = vec3(right_xz.x / right_length, 0.0, right_xz.y / right_length);
	vec3 forward = vec3(-right.z, 0.0, right.x);
	float active = step(fade_in_start, camera_distance) * step(camera_distance, fade_out_end);
	mat4 billboard_world = mat4(
		vec4(right * width * active, 0.0),
		vec4(0.0, height * active, 0.0, 0.0),
		vec4(forward * active, 0.0),
		vec4(seated_foot, 1.0)
	);
	mat3 billboard_rotation = mat3(right, vec3(0.0, 1.0, 0.0), forward);
	float slot = floor(INSTANCE_CUSTOM.x + 0.5);
	float column = mod(slot, atlas_columns);
	float row = floor(slot / atlas_columns);
	float u_local = INSTANCE_CUSTOM.z < 0.0 ? (1.0 - UV.x) : UV.x;
	vec2 cell_uv = clamp(vec2(u_local, UV.y), vec2(0.002), vec2(0.998));
	float fade_in = smoothstep(fade_in_start, fade_in_end, camera_distance);
	float fade_out = 1.0 - smoothstep(fade_out_start, fade_out_end, camera_distance);
	float dist_haze = smoothstep(haze_start, haze_full, camera_distance);
	float valley_share = 1.0 - smoothstep(haze_valley_height, haze_peak_height, seated_foot.y);

	atlas_uv = (vec2(column, row) + cell_uv) / vec2(atlas_columns, atlas_rows);
	distance_fade = fade_in * fade_out;
	mip_alpha_boost = mix(1.0, 1.38, smoothstep(600.0, 2200.0, camera_distance));
	shade_tint = mix(vec3(0.91, 0.94, 0.88), vec3(1.08, 1.05, 0.96), INSTANCE_CUSTOM.y);
	// A mesma perspectiva aérea do chão (apply_distant_haze em wilds_ground_color.gdshaderinc).
	haze_color = mix(haze_deep_color, haze_day_color, dist_haze * dist_haze);
	haze_color = mix(haze_color, haze_night_color, night_glow);
	haze_amount = clamp(dist_haze * mix(0.55, 1.15, valley_share) * haze_strength, 0.0, 0.76);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard_world;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * billboard_rotation;
	// Normal em domo para a copa receber luz direcional do sol e luz ambiente do ceu.
	NORMAL = normalize(vec3(VERTEX.x * 1.1, 0.45 + VERTEX.y * 0.55, 0.45));
}


void fragment() {
	if (distance_fade < 0.999 && distance_fade <= bayer_4x4(FRAGCOORD.xy)) {
		discard;
	}

	vec4 sample_color = texture(albedo_atlas, atlas_uv);
	float alpha = sample_color.a * mip_alpha_boost;

	ALBEDO = in_gloom(mix(sample_color.rgb * shade_tint, haze_color, haze_amount));
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.88;
	SPECULAR = 0.05;
}


void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndotl + 0.48) / 1.48, 0.0, 1.0);
	float lit = wrap * mix(0.34, 1.0, ATTENUATION);
	float back_sun = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.4);
	float edge_rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.7);
	float sun_side = clamp(ndotl * 0.5 + 0.5, 0.0, 1.0);
	float edge_glow = (back_sun * 0.65 + edge_rim * sun_side * 0.48) * ATTENUATION;
	vec3 sun_warmth = mix(vec3(1.0), warm_sun_tint, wrap * wrap * 0.48);
	vec3 direct = ALBEDO * sun_warmth * lit;
	vec3 translucent = ALBEDO * backlight_tint * edge_glow * translucency_strength;

	DIFFUSE_LIGHT += (direct + translucent) * LIGHT_COLOR / PI;
}
