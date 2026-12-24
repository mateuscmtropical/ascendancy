// O caminho de brilho do sol na água, igual na de perto (river_water) e na de longe
// (river_water_far): cada pincelada é uma ondinha virada bem para o sol. O desenho das ondas é lido
// numa escala que dobra com a distância, então o brilho não vira ruído nem some lá no fundo.

global uniform vec3 sun_direction;
uniform float glitter_strength : hint_range(0.0, 6.0) = 2.6;
// Inclinação das ondinhas: maior, o caminho do sol fica mais largo.
uniform float glitter_spread : hint_range(0.02, 0.6) = 0.2;
// Quanto a ondinha precisa ser alta para a crista branquear: no meio da água e rente à margem.
uniform vec2 crest_need = vec2(0.12, 0.045);


// 1 com o sol rente ao horizonte, 0 com ele alto.
float low_sun_share() {
	return 1.0 - smoothstep(0.12, 0.42, -sun_direction.y);
}


// Na hora dourada a água larga o azul vivo do meio-dia e fica ardósia, meio lilás.
vec3 evening_water(vec3 color, float sun_share) {
	float light = dot(color, vec3(0.25, 0.6, 0.15));

	return mix(color, light * vec3(0.95, 1.0, 1.7) + vec3(0.03, 0.03, 0.05), 0.7 * low_sun_share() * sun_share);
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

	return smoothstep(need, need + 0.03, height);
}
