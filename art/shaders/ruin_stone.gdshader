shader_type spatial;

// Pedra velha das masmorras: a textura da peça (UV em metros) mais o que o tempo fez nela, tudo tirado da
// posição no mundo, para duas peças iguais nunca ficarem iguais: manchas largas de cor, escorrido escuro nas
// paredes, musgo no que olha para cima e nas juntas, e umidade no pé (alfa da cor do vértice, do Blender).

uniform sampler2D albedo_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
// O arenito varia do avermelhado (tint) ao acinzentado do tempo.
uniform vec3 aged_tint : source_color = vec3(1.08, 1.12, 1.04);
uniform vec3 moss_color : source_color = vec3(0.4, 0.52, 0.18);
uniform float normal_strength = 0.8;
uniform float blotch_amount = 0.35;
uniform float streak_amount = 0.22;
uniform float moss_amount = 0.6;
uniform float damp_amount = 0.45;
uniform float roughness = 0.95;

varying vec3 world_point;
varying vec3 world_normal;


float random_at(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * 0.1031);

	mixed += dot(mixed, mixed.yzx + 33.33);

	return fract((mixed.x + mixed.y) * mixed.z);
}


float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 inside = fract(point);

	inside = inside * inside * (3.0 - 2.0 * inside);

	return mix(
			mix(random_at(cell), random_at(cell + vec2(1.0, 0.0)), inside.x),
			mix(random_at(cell + vec2(0.0, 1.0)), random_at(cell + vec2(1.0, 1.0)), inside.x),
			inside.y);
}


// Cada oitava gira: sem isso a grade do ruído vira xadrez na parede.
const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));


float cloud_noise(vec2 point) {
	point = TURN * point;

	return value_noise(point) * 0.6 + value_noise(TURN * point * 2.7 + 11.3) * 0.28 + value_noise(point * 7.1 + 5.7) * 0.12;
}


void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}


void fragment() {
	vec3 facing = normalize(world_normal);
	float upward = clamp(facing.y, 0.0, 1.0);
	// Coordenada de mancha: no chão, x e z; na parede, ao longo dela e a altura.
	float along = abs(facing.x) > abs(facing.z) ? world_point.z : world_point.x;
	vec2 patch_point = upward > 0.6 ? world_point.xz : vec2(along + world_point.x * 0.3, world_point.y);
	float blotch = cloud_noise(patch_point * 0.22);
	float streak = value_noise(vec2(patch_point.x * 1.1 + blotch * 2.0, patch_point.y * 0.16 + 3.0)) * (1.0 - upward);
	float fine = value_noise(TURN * patch_point * 2.3 + 20.0);
	float damp = 1.0 - COLOR.a;
	// Duas leituras da textura (a segunda girada e noutra escala), trocadas por manchas largas: de
	// perto a mesma pedra não se repete pela parede toda.
	vec2 other_uv = TURN * UV * 0.63 + vec2(0.37, 0.71);
	float pick = smoothstep(0.4, 0.6, value_noise(patch_point * 0.35 + 7.0));
	vec3 stone = mix(texture(albedo_texture, UV).rgb, texture(albedo_texture, other_uv).rgb, pick);

	stone *= tint * COLOR.rgb;
	float luminance = dot(stone, vec3(0.3, 0.6, 0.1));
	float moss = smoothstep(0.42, 0.72, blotch + upward * 0.22 + damp * 0.3 + (fine - 0.5) * 0.35 - (1.0 - moss_amount) * 0.5);

	stone *= mix(vec3(1.0), aged_tint, smoothstep(0.35, 0.7, blotch));
	stone *= 1.0 + (blotch - 0.5) * 2.0 * blotch_amount;
	stone *= 1.0 - streak_amount * smoothstep(0.5, 0.95, streak);
	stone *= 1.0 - damp_amount * damp * damp;
	moss *= moss_amount * (0.3 + 0.7 * max(upward, damp));
	stone = mix(stone, moss_color * (0.5 + luminance * 1.2) * (0.6 + fine * 0.8), moss);

	ALBEDO = stone;
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
	NORMAL_MAP = mix(texture(normal_texture, UV).rgb, texture(normal_texture, other_uv).rgb, pick);
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - moss * 0.6);
}
