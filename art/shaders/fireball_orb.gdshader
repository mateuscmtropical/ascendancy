shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Bola de fogo da magia (features/combat/fireball.tscn): disco virado para a câmera, miolo quente
// quase branco e borda de labaredas roída por ruído que corre para fora, com o gradiente de fogo
// das explosões (art/vfx/flipbooks/fire_ramp.tres) quebrado em faixas como o resto do jogo. Serve à
// bola na mão e em voo e às partículas de chama e faísca dela (COLOR.a dá a opacidade).

uniform sampler2D fire_ramp : source_color, repeat_disable;
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform float fire_energy = 2.4;
// Parte do gradiente de fogo usada: do calor da borda ao do miolo.
uniform float rim_heat : hint_range(0.0, 1.0) = 0.4;
uniform float core_heat : hint_range(0.0, 1.0) = 1.0;
// Quanto o ruído rói a borda (0 = disco liso) e a velocidade com que as labaredas correm.
uniform float raggedness : hint_range(0.0, 1.0) = 0.5;
uniform float flow_speed = 0.9;
uniform float fire_bands = 4.0;
// Metros em que a bola some macia ao encostar no que está atrás dela.
uniform float depth_fade_distance = 0.15;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform float opacity = 1.0;
// Quanto a bola desce no gradiente de fogo (Fireball.heat_shift_for): positivo clareia para o
// amarelo, negativo esquenta para o laranja e o vermelho. A energia acompanha: com o brilho cheio
// o vermelho estoura em branco-amarelo na tela (glow), e a bola cheia já é grande.
instance uniform float heat_shift = 0.0;
// Giro do estouro (voltas por segundo; 0 na bola na mão): o fogo roda em redemoinho com braços de
// espiral mais quentes (pedido do dono: a explosão rodando).
instance uniform float spin = 0.0;
instance uniform float blue_heat = 0.0;
uniform float spiral_arms = 3.0;
uniform float spiral_twist = 1.6;

varying float seed;


// The fire past the classic full charge (Fireball.blue_heat_for): the same flame at the hotter end,
// violet on the way and blue-white at the top.
vec3 bluer(vec3 flame, float share) {
	float light = clamp(dot(flame, vec3(0.35, 0.5, 0.15)), 0.0, 1.0);
	vec3 blue = mix(mix(vec3(0.03, 0.05, 0.5), vec3(0.12, 0.4, 1.0), smoothstep(0.0, 0.45, light)),
			vec3(0.85, 0.95, 1.0), smoothstep(0.45, 0.85, light));

	return mix(flame, blue, share);
}


// Quebra value (0..1) em bands faixas com a borda macia; bands < 1 deixa como está.
float banded(float value, float bands) {
	float scaled = value * bands;

	if (bands < 1.0) {
		return value;
	}

	return clamp((floor(scaled) + smoothstep(0.4, 0.6, fract(scaled))) / bands, 0.0, 1.0);
}


// 0 encostado na cena atrás do pixel, 1 a depth_fade_distance ou mais à frente dela.
float soft_depth_fade(vec2 screen_uv, float view_depth, mat4 inverse_projection) {
	float scene_depth = texture(depth_texture, screen_uv).r;
	vec4 scene_point = inverse_projection * vec4(screen_uv * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + view_depth;

	return smoothstep(0.0, depth_fade_distance, behind);
}


void vertex() {
	mat4 facing_camera = mat4(
			normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]) * length(MODEL_MATRIX[2]),
			MODEL_MATRIX[3]);

	seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61 + INSTANCE_CUSTOM.x);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing_camera;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float radius = length(point);
	// Giro rígido: a torção da espiral é fixa (spiral_twist). Girar o miolo mais depressa somava
	// com o TIME do jogo e, minutos depois, a espiral virava anéis finos.
	float turned = fract(TIME * spin);
	float around = atan(point.y, point.x) / TAU + turned;
	vec2 swirled = mat2(vec2(cos(turned * TAU), sin(turned * TAU)), vec2(-sin(turned * TAU), cos(turned * TAU))) * point;
	float arms = smoothstep(-0.35, 0.35, sin((around * spiral_arms + radius * spiral_twist) * TAU));
	float arm_share = min(spin * 3.0, 1.0);
	vec2 outward_flow = vec2(around * 3.0 + seed, radius * 0.7 - TIME * flow_speed);
	float tongues = texture(noise_texture, outward_flow).r;
	float swirl = texture(noise_texture, swirled * 0.45 + vec2(seed, TIME * flow_speed * 0.4)).r;
	float reach = radius + (tongues - 0.5) * raggedness;
	float body = 1.0 - smoothstep(0.55, 0.95, reach);
	// O estouro girando é bola de poder inteira acesa: miolo branco-amarelo, borda laranja-vermelha.
	float heat = clamp(
			1.0 - reach * (1.05 - 0.25 * arm_share) + (swirl - 0.5) * 0.35
			+ (arms - 0.5) * 0.7 * arm_share - 0.1 * arm_share, 0.0, 1.0);
	float ramp_point = mix(rim_heat, core_heat, banded(heat, fire_bands)) + heat_shift;
	vec3 flame = texture(fire_ramp, vec2(clamp(ramp_point, 0.12, 1.0), 0.5)).rgb;

	flame = bluer(flame, blue_heat);

	ALBEDO = flame * fire_energy * (1.0 + heat_shift * 0.5) * (1.0 - arm_share * 0.35);
	ALPHA = clamp(body * (0.55 + heat + arm_share * 0.4), 0.0, 1.0) * opacity * COLOR.a
			* soft_depth_fade(SCREEN_UV, VERTEX.z, INV_PROJECTION_MATRIX);
}
