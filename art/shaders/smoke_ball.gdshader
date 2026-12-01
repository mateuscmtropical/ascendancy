shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_disabled;

// Bola de fumaça desenhada da explosão (features/destruction/smoke_balls.gd): esfera baixa de
// polígonos, encaroçada no vértice, com luz em faixas duras, sombra colorida, contorno escuro na
// borda, manchas de brasa enquanto quente e um desfazer em recorte (alpha scissor, sem
// transparência: opaca é mais barata que quad translúcido e ordena sozinha). Os dados de cada
// bola vêm de INSTANCE_CUSTOM: x = semente, y = calor (0 a 1), z = quanto já se desfez (0 a 1),
// w = escuridão (0 = fumaça do pé, 1 = fuligem da coluna).

uniform vec3 light_color : source_color = vec3(0.56, 0.47, 0.43);
uniform vec3 dark_color : source_color = vec3(0.24, 0.19, 0.19);
uniform vec3 shadow_tint : source_color = vec3(0.42, 0.26, 0.38);
uniform vec3 outline_color : source_color = vec3(0.12, 0.06, 0.07);
uniform vec3 ember_color : source_color = vec3(1.0, 0.45, 0.1);
uniform float ember_energy = 2.2;
uniform float light_bands = 3.0;
uniform float band_softness : hint_range(0.0, 0.25) = 0.03;
// Fração da borda (1 - N·V) que vira contorno.
uniform float outline_share : hint_range(0.0, 1.0) = 0.22;
// Quanto os caroços empurram o vértice, em raios da bola, e quantos por volta.
uniform float lump_depth : hint_range(0.0, 0.5) = 0.16;
uniform float lump_frequency = 2.3;
// Quanto da luz do céu (azul) clareia a fumaça: pouco, para o lado sem sol ficar quente e escuro.
uniform float sky_light_share : hint_range(0.0, 1.0) = 0.4;
uniform sampler2D patch_noise : filter_linear_mipmap, repeat_enable;

varying float seed;
varying float heat;
varying float dissolve;
varying float darkness;
varying vec3 sphere_point;


// Caroço suave em torno da esfera: três ondas cruzadas, deslocadas pela semente (sem textura no
// vértice, só aritmética).
float lump_at(vec3 direction, float offset) {
	vec3 wave = sin(direction * lump_frequency * 3.0 + vec3(offset, offset * 1.7, offset * 2.3));

	return (wave.x * wave.y + wave.y * wave.z + wave.z * wave.x) / 3.0;
}


float banded(float value, float bands) {
	float scaled = value * bands;

	return clamp((floor(scaled) + smoothstep(0.5 - band_softness, 0.5 + band_softness, fract(scaled)))
			/ bands, 0.0, 1.0);
}


void vertex() {
	vec3 direction = normalize(VERTEX);

	seed = INSTANCE_CUSTOM.x;
	heat = INSTANCE_CUSTOM.y;
	dissolve = INSTANCE_CUSTOM.z;
	darkness = INSTANCE_CUSTOM.w;
	sphere_point = direction;
	// Achatada embaixo: a bola assenta no chão em vez de rolar sobre um ponto.
	VERTEX = direction * (1.0 + lump_depth * lump_at(direction, seed * 17.0));
	VERTEX.y = max(VERTEX.y, -0.7);
}


void fragment() {
	vec2 patch_uv = vec2(atan(sphere_point.z, sphere_point.x) / TAU * 2.0, sphere_point.y * 0.6)
			+ vec2(seed * 3.1, seed * 1.3);
	float noise = texture(patch_noise, patch_uv).r;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim_pixel = max(fwidth(rim), 0.002);
	float outline = smoothstep(1.0 - outline_share - rim_pixel, 1.0 - outline_share + rim_pixel, rim);
	// A brasa fica nas manchas mais fundas do ruído e encolhe enquanto esfria, de borda dura.
	float ember_level = mix(1.05, 0.42, heat);
	float noise_pixel = max(fwidth(noise), 0.002);
	float ember = smoothstep(ember_level - noise_pixel, ember_level + noise_pixel, noise)
			* (1.0 - outline);
	vec3 body = mix(light_color, dark_color, darkness);

	ALBEDO = mix(mix(body, outline_color, outline), ember_color * 0.4, ember);
	EMISSION = ember_color * ember * ember_energy * heat;
	AO = sky_light_share;
	// Desfaz em recorte: os pedaços onde o ruído é mais alto somem primeiro.
	ALPHA = step(dissolve, 1.0 - noise * 0.98);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}


void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;

	DIFFUSE_LIGHT += LIGHT_COLOR * mix(shadow_tint * 0.35, vec3(1.0), banded(facing, light_bands))
			/ PI;
}
