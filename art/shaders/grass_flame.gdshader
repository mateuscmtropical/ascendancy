shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Labareda desenhada do capim em chamas (features/destruction/grass_fire_ring.gd): quad em pé
// virado para a câmera, com a base no chão, num MultiMesh. A chama é procedural: um perfil de
// língua que afina para cima, rasgado por ruído correndo para cima, em três faixas chapadas
// (miolo amarelo-claro, amarelo, laranja) com contorno vermelho-escuro; em cima sai um fio de
// fumaça escura. Cada labareda acende quando o fogo chega nela, queima e apaga deixando a fumaça.
// INSTANCE_CUSTOM: x = segundo em que acende, y = segundos que queima, z = semente.

uniform sampler2D flame_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 core_color : source_color = vec3(1.0, 0.96, 0.78);
uniform vec3 inner_color : source_color = vec3(1.0, 0.8, 0.3);
uniform vec3 outer_color : source_color = vec3(1.0, 0.5, 0.11);
uniform vec3 outline_color : source_color = vec3(0.7, 0.16, 0.06);
uniform vec3 smoke_color : source_color = vec3(0.1, 0.08, 0.08);
uniform float flame_energy = 1.4;
uniform float smoke_opacity : hint_range(0.0, 1.0) = 0.7;
// Fração da altura do quad que a chama ocupa; o resto é da fumaça.
uniform float flame_share : hint_range(0.2, 1.0) = 0.72;
uniform float flicker_speed = 1.7;
uniform float outline_width = 0.045;
// A labareda some perto da câmera (em metros dela): de invisível em near_fade_from a inteira em
// near_fade_to. O campo em chamas não tapa mais o boneco nem o alvo com labaredas coladas na lente.
uniform float near_fade_from = 1.5;
uniform float near_fade_to = 6.0;

// Segundos desde o estouro.
instance uniform float elapsed = 0.0;

varying float burning;
varying float smoking;
varying float seed;


void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	vec3 forward = cross(right, up);
	float width = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	float lit = INSTANCE_CUSTOM.x;
	float burn = INSTANCE_CUSTOM.y;
	float since = elapsed - lit;

	seed = INSTANCE_CUSTOM.z;
	burning = smoothstep(0.0, 0.35, since) * (1.0 - smoothstep(burn - 1.8, burn, since));
	smoking = smoothstep(0.2, 1.2, since) * (1.0 - smoothstep(burn, burn + 2.5, since));

	float active = float(burning > 0.001 || smoking > 0.001);
	mat4 billboard = mat4(
			vec4(right * width * active, 0.0),
			vec4(up * height * active, 0.0),
			vec4(forward * active, 0.0),
			vec4(center, 1.0));

	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	float across = UV.x - 0.5;
	float rise = 1.0 - UV.y;
	float flame_top = flame_share * burning;
	vec2 noise_uv = vec2(UV.x * 0.7 + seed, rise * 0.8 - TIME * flicker_speed * 0.4);
	float noise = texture(flame_noise, noise_uv).r - 0.5;
	// O alto da chama varia pela largura: duas ou três pontas de alturas diferentes, que dançam.
	float tips = texture(flame_noise, vec2(UV.x * 1.4 + seed * 5.0, TIME * 0.25 + seed)).r;
	float local_top = flame_top * (0.55 + 0.75 * tips);
	// Língua: larga na base, fina e pontuda no alto, rasgada pelo ruído que sobe.
	float height_share = clamp(rise / max(local_top, 0.001), 0.0, 1.0);
	float half_width = 0.4 * pow(1.0 - height_share, 0.5) * float(rise < local_top);
	// Fendas que sobem do meio para cima abrem a chama em duas ou três línguas.
	float split = (0.5 + 0.5 * sin((UV.x * 2.5 + seed) * TAU)) * height_share * 0.22;
	float tongue = half_width - abs(across + noise * 0.25 * height_share) + noise * 0.12 - split;
	float pixel = max(fwidth(tongue), 0.002);
	float flame = smoothstep(-pixel, pixel, tongue);
	float smoke = 0.0;

	if (smoking > 0.001 && flame < 0.999 && rise >= flame_top * 0.6 && rise < 1.0) {
		// Fio de fumaça: sobe do alto da chama, ondula e se rasga em fiapos.
		vec2 smoke_uv = vec2(UV.x * 0.5 + seed * 2.0, rise * 0.6 - TIME * 0.12);
		float wisp = texture(flame_noise, smoke_uv).r;
		float smoke_width = 0.1 + 0.18 * rise;
		float smoke_shape = smoke_width - abs(across + (wisp - 0.5) * 0.5 * rise);

		smoke = smoothstep(-pixel, pixel, smoke_shape)
				* smoothstep(0.4, 0.46, wisp)
				* smoothstep(flame_top * 0.6, flame_top * 0.6 + 0.12, rise)
				* (1.0 - smoothstep(0.75, 1.0, rise))
				* smoking;
	}

	float alpha = max(flame, smoke * smoke_opacity);

	if (alpha <= 0.001) {
		discard;
	}

	float inner = smoothstep(outline_width - pixel, outline_width + pixel, tongue);
	float middle = smoothstep(0.12 - pixel, 0.12 + pixel, tongue);
	float core = smoothstep(0.2 - pixel, 0.2 + pixel, tongue);
	vec3 flame_color = mix(mix(mix(outline_color, outer_color, inner), inner_color, middle), core_color,
			core);

	ALBEDO = mix(smoke_color, flame_color * flame_energy, flame);
	ALPHA = alpha * smoothstep(near_fade_from, near_fade_to, -VERTEX.z);
}
