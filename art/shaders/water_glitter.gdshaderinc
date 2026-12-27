// O caminho de brilho do sol na água, igual na de perto (river_water) e na de longe
// (river_water_far): cada pincelada é uma ondinha virada bem para o sol. O desenho das ondas é lido
// numa escala que dobra com a distância, então o brilho não vira ruído nem some lá no fundo.

#include "res://art/shaders/sky_state.gdshaderinc"

uniform float glitter_strength : hint_range(0.0, 6.0) = 2.6;
// Inclinação das ondinhas: maior, o caminho do sol fica mais largo.
uniform float glitter_spread : hint_range(0.02, 0.6) = 0.23;
// Película discreta sob as pinceladas, só no caminho estreito da luz solar.
uniform float glitter_sheen : hint_range(0.0, 0.25) = 0.045;
// Quanto a ondinha precisa ser alta para a crista branquear: no meio da água e rente à margem.
uniform vec2 crest_need = vec2(0.15, 0.065);
// Paleta corrida da água abrigada; todas as cores são sRGB no Inspector.
uniform vec3 sheltered_shoal_color : source_color = vec3(0.48, 0.86, 0.73);
uniform vec3 sheltered_body_color : source_color = vec3(0.16, 0.66, 0.68);
uniform vec3 sheltered_deep_color : source_color = vec3(0.07, 0.45, 0.55);
// Leito de reserva na passagem de detalhe e na água sem leitura da tela.
uniform vec3 far_floor_color : source_color = vec3(0.43, 0.40, 0.29);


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


// UV2: x é a distância transversal/radial normalizada ao bordo geométrico, que fica sob a margem;
// y é a profundidade do centro em metros. Perfil aproximado do mesmo leito (BED_REACH/BANK_REACH
// e LEVEE_HEIGHT de WildsRivers), sem novos vértices, texturas ou leituras de profundidade.
float bed_column(float at, float center_depth) {
	float bank = smoothstep(0.45 / 2.6, 1.0, abs(at));

	return max(mix(center_depth, -0.45, bank), 0.0);
}


float profiled_column(vec2 profile, float sampled_floor, float fallback_column) {
	if (profile.y <= 0.0) {
		return fallback_column;
	}

	// Nos cruzamentos de superfícies, a margem geométrica de uma fita pode ficar sobre fundo
	// profundo. A amostra do chão nos vértices usa o nível daquela própria fita, não o da lagoa.
	// Sem UV de chão, sampled_floor é zero e vale apenas o perfil nominal.
	return max(bed_column(profile.x, profile.y), sampled_floor);
}


// Água rasa jade junto à margem, turquesa no corpo e azul no fundo; duas escalas da mesma textura
// deixam ler a água, não um tapete uniforme. Não há nova amostra em relação à versão anterior.
vec3 sheltered_color(sampler2D noise, vec2 at, float body) {
	float patches = texture(noise, at * 0.021 + TIME * vec2(0.003, 0.002)).r;
	float ripples = texture(noise, at * vec2(0.09, 0.16) - TIME * vec2(0.006, 0.01)).r;
	vec3 color = mix(sheltered_shoal_color, sheltered_body_color, smoothstep(0.04, 0.62, body));
	color = mix(color, sheltered_deep_color, smoothstep(0.62, 1.0, body));
	float pattern = smoothstep(0.22, 0.78, patches * 0.7 + ripples * 0.3);

	return color * mix(0.88, 1.12, pattern);
}


// Os dois LODs usam a mesma faixa e as mesmas ilhas de espuma da margem.
float shore_foam_level(float column, float phase, float width, float amount, float sheltered) {
	float wave = 0.8 + 0.2 * sin(TIME * 1.4 + phase * 6.0);
	float groups = mix(0.68, 1.0, smoothstep(0.25, 0.67, phase));

	return (1.0 - smoothstep(width * 0.15, width, column)) * amount * wave * groups
			* mix(1.0, 0.7, sheltered);
}


float foam_cut(float noise, float level) {
	return smoothstep(1.0 - level - 0.03, 1.0 - level + 0.03, noise) * step(0.001, level);
}


// Espuma esticada no rumo da correnteza, também no LOD distante.
float streak_foam(sampler2D noise, vec2 position, vec2 velocity, float scale) {
	float speed = length(velocity);
	vec2 along = velocity / max(speed, 0.001);
	vec2 across = vec2(-along.y, along.x);
	vec2 stretched = vec2(dot(position, along) * 0.25, dot(position, across) * 1.6) * scale;

	stretched.x -= TIME * speed * 0.25 * scale;

	return texture(noise, stretched).r;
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

	float path = exp(-reach * reach * 0.22);
	float sheen = glitter_sheen * exp(-reach * reach * 0.8);

	return tint * (dab * path + sheen) * glitter_strength * sun_share;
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
