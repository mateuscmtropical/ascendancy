// O caminho de brilho do sol na água, igual na de perto (river_water) e na de longe
// (river_water_far): cada pincelada é uma ondinha virada bem para o sol. O desenho das ondas é lido
// numa escala que dobra com a distância, então o brilho não vira ruído nem some lá no fundo.

#include "res://art/shaders/sky_state.gdshaderinc"

uniform float glitter_strength : hint_range(0.0, 6.0) = 2.6;
// Inclinação das ondinhas: maior, o caminho do sol fica mais largo.
uniform float glitter_spread : hint_range(0.02, 0.6) = 0.2;
// Quanto a ondinha precisa ser alta para a crista branquear: no meio da água e rente à margem.
uniform vec2 crest_need = vec2(0.12, 0.045);


// 1 com o sol rente ao horizonte, 0 com ele alto.
float low_sun_share() {
	return 1.0 - smoothstep(0.12, 0.42, -sun_direction.y);
}


// Com o sol baixo a água espelha menos o céu claro: fica funda e roxa, e o caminho do sol salta dela.
float dusk_mirror(float sun_share) {
	return mix(1.0, 0.36, low_sun_share() * sun_share);
}


// Quanto de luz do céu chega à água: pouca de noite e debaixo do temporal.
float water_light(float sun_share) {
	return mix(0.3, 1.0, sun_share) * (1.0 - 0.62 * storm_amount);
}


// Na hora dourada a água larga o azul vivo do meio-dia e fica ardósia, meio lilás; de noite e no
// temporal escurece com o céu.
vec3 water_mood(vec3 color, float sun_share) {
	float light = dot(color, vec3(0.25, 0.6, 0.15));
	vec3 slate = light * vec3(0.95, 1.0, 1.7) + vec3(0.03, 0.03, 0.05);
	float greyness = max(0.7 * low_sun_share() * sun_share, max(0.6 * storm_amount, 0.5 * (1.0 - sun_share)));

	return mix(color, slate, greyness) * water_light(sun_share);
}


// 1 na água de rio e lagoa (WildsRiverFlow.SHELTERED no alfa do vértice), 0 no lago grande e nas
// crateras: abrigada do vento, não tem crista branca e é clara, cor de turquesa.
float sheltered_share(float vertex_alpha) {
	return step(0.6, vertex_alpha) * step(vertex_alpha, 0.9);
}


// A cor dela: turquesa que escurece com o fundo (body, 0 a 1), com manchas claras largas.
vec3 sheltered_color(sampler2D noise, vec2 at, float body) {
	float patches = texture(noise, at * 0.021 + TIME * vec2(0.003, 0.002)).r;
	float ripples = texture(noise, at * vec2(0.09, 0.16) - TIME * vec2(0.006, 0.01)).r;
	vec3 color = mix(vec3(0.17, 0.58, 0.45), vec3(0.02, 0.24, 0.3), smoothstep(0.3, 1.0, body));

	return mix(color, vec3(0.27, 0.62, 0.52), 0.2 * smoothstep(0.3, 0.85, patches * 0.6 + ripples * 0.4));
}


vec2 glitter_slope(sampler2D ripples, vec2 at, float scale) {
	vec2 first = texture(ripples, at * scale + TIME * vec2(0.021, 0.013)).xy;
	vec2 second = texture(ripples, at * scale * 1.63 - TIME * vec2(0.017, 0.024) + 0.37).xy;

	return first + second - 1.0;
}


// toward_eye: do ponto para a câmera (mundo). sun_share: força do sol (0 de noite).
vec3 sun_glitter(sampler2D ripples, vec3 point, vec3 toward_eye, float distance_to_eye, float sun_share) {
	vec3 toward_sun = -sun_direction;

	if (sun_share <= 0.01 || toward_sun.y <= 0.0) {
		return vec3(0.0);
	}

	vec3 halfway = normalize(toward_eye + toward_sun);
	vec2 wanted = halfway.xz / max(halfway.y, 0.05);
	float reach = length(wanted) / glitter_spread;

	// Longe do caminho do sol nenhuma ondinha alcança: sem as leituras.
	if (reach > 3.2) {
		return vec3(0.0);
	}

	float level = max(log2(distance_to_eye / 14.0), 0.0);
	float scale = 0.16 * exp2(-floor(level));
	vec2 near_slope = glitter_slope(ripples, point.xz, scale);
	vec2 far_slope = glitter_slope(ripples, point.xz, scale * 0.5);
	vec2 slope = mix(near_slope, far_slope, smoothstep(0.0, 1.0, fract(level))) * glitter_spread * 2.2;
	vec2 miss = (slope + wanted) / (glitter_spread * 0.3);
	float dab = smoothstep(0.42, 0.62, exp(-dot(miss, miss) * 0.5));
	float low_sun = low_sun_share();
	vec3 tint = mix(vec3(1.0, 0.97, 0.9), vec3(1.0, 0.8, 0.52), low_sun);

	return tint * dab * exp(-reach * reach * 0.22) * glitter_strength * sun_share;
}


// Cristas brancas pintadas: riscos curtos espalhados pela água, juntos em bandos e mais cerrados
// rente à margem (near_shore 1). Devolve quanto do ponto é espuma.
float wave_crests(sampler2D ripples, vec3 point, float distance_to_eye, float near_shore) {
	float level = max(log2(distance_to_eye / 9.0) * 0.72, 0.0);
	float scale = 0.14 * exp2(-floor(level));
	vec2 near_slope = glitter_slope(ripples, point.xz, scale);
	vec2 far_slope = glitter_slope(ripples, point.xz, scale * 0.5);
	float height = dot(mix(near_slope, far_slope, smoothstep(0.3, 0.7, fract(level))), vec2(0.8, 0.6));
	float flock = texture(ripples, point.xz * 0.0035 + TIME * 0.0008).x - 0.5;
	float need = mix(crest_need.x, crest_need.y, near_shore) - flock * 0.25;

	return smoothstep(need, need + 0.03, height) * mix(1.0, 0.45, smoothstep(150.0, 800.0, distance_to_eye));
}
