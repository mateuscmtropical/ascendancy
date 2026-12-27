shader_type sky;
render_mode use_half_res_pass;

// Céu da cidade: azul saturado de dia, hora dourada (céu malva e pêssego, nuvens creme e lilás),
// pôr do sol quente, noite azul-marinho quase preta com milhares de estrelas nítidas (quentes e frias) num
// campo ralo e juntas em dois braços longos de um redemoinho, as mais fortes com halo e raios de
// difração, um astro dourado no fim do braço quente e a lua; cúmulos pintados que andam devagar (só
// vultos de noite) e fiapos altos; estrelas cadentes e eclipses vindos de features/sky/day_night_cycle.gd. Tudo na direção
// do olhar (EYEDIR).
// Os cúmulos vêm de um atlas (tools_src/bake_clouds.py) com a luz guardada por direção, então o
// mesmo desenho responde ao sol de qualquer lado: umas poucas leituras por pixel. O teto de temporal
// é macio e caro (dezenas de ruídos por pixel): sai do passe de meia resolução.
// Desempenho: o Godot refaz a radiância (luz ambiente e reflexo vindos do céu) sempre que um uniform
// do material muda ou o shader lê TIME. Por isso o tempo que move nuvens e estrelas é o global
// sky_time (não suja o material) e o script só reescreve sol, lua e quantidades quando a mudança
// aparece. Partes invisíveis no pixel (céu noturno de dia, lua longe, nuvem sem cobertura) pulam.

const int METEOR_SLOTS = 8;
const int CLOUD_OCTAVES = 4;
const vec2 CLOUD_ATLAS = vec2(4.0, 2.0);
// Altura da linha da barriga no desenho do atlas (fração do quadro, de baixo para cima).
const float CLOUD_BELLY = 0.1;
// Cada nuvem: rumo (voltas), altura da barriga (radianos), largura (radianos) e quadro do atlas
// (+100 = espelhada). De trás para a frente.
const int CLOUD_COUNT = 18;
const vec4 CLOUDS[CLOUD_COUNT] = {
	vec4(0.03, 0.02, 0.62, 3.0), vec4(0.2, 0.015, 0.55, 104.0), vec4(0.36, 0.02, 0.6, 3.0),
	vec4(0.52, 0.02, 0.58, 4.0), vec4(0.67, 0.015, 0.66, 103.0), vec4(0.86, 0.02, 0.6, 4.0),
	vec4(0.115, 0.04, 0.95, 0.0), vec4(0.29, 0.05, 0.82, 5.0), vec4(0.455, 0.045, 1.0, 1.0),
	vec4(0.6, 0.05, 0.86, 102.0), vec4(0.76, 0.045, 1.0, 100.0), vec4(0.95, 0.05, 0.92, 105.0),
	vec4(0.17, 0.42, 0.4, 7.0), vec4(0.4, 0.5, 0.36, 6.0), vec4(0.545, 0.36, 0.44, 107.0),
	vec4(0.7, 0.55, 0.36, 106.0), vec4(0.89, 0.44, 0.42, 7.0), vec4(0.04, 0.62, 0.34, 106.0)
};

uniform sampler2D clouds_side : hint_default_transparent, repeat_disable, filter_linear_mipmap;
uniform sampler2D clouds_deep : hint_default_transparent, repeat_disable, filter_linear_mipmap;
uniform vec3 zenith_day_color : source_color = vec3(0.045, 0.39, 0.75);
uniform vec3 middle_day_color : source_color = vec3(0.105, 0.52, 0.81);
uniform vec3 horizon_day_color : source_color = vec3(0.52, 0.86, 0.98);
uniform vec3 zenith_golden_color : source_color = vec3(0.53, 0.38, 0.49);
uniform vec3 middle_golden_color : source_color = vec3(0.80, 0.55, 0.59);
uniform vec3 horizon_golden_color : source_color = vec3(1.0, 0.79, 0.61);
// O entardecer permanece quente em todo o céu, com mais luz e calor no rumo do sol.
uniform float golden_sky_fill : hint_range(0.0, 1.0) = 0.84;
uniform vec3 zenith_night_color : source_color = vec3(0.035, 0.06, 0.17);
uniform vec3 horizon_night_color : source_color = vec3(0.09, 0.16, 0.32);
uniform vec3 sunset_color : source_color = vec3(1.0, 0.55, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.91, 0.75);
uniform vec3 sun_horizon_glow_color : source_color = vec3(1.0, 0.94, 0.85);
uniform vec3 ground_color : source_color = vec3(0.35, 0.42, 0.33);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.985, 0.95);
uniform vec3 cloud_shade_color : source_color = vec3(0.6, 0.73, 0.94);
uniform vec3 cloud_golden_lit_color : source_color = vec3(1.0, 0.88, 0.55);
// Entre a crista e a barriga a nuvem passa pelo pêssego.
uniform vec3 cloud_golden_middle_color : source_color = vec3(0.97, 0.73, 0.61);
uniform vec3 cloud_golden_shade_color : source_color = vec3(0.58, 0.45, 0.62);
// Intervalo, peso da crista e cor das dobras: conservam os meios-tons gravados nos atlas.
uniform vec2 golden_crest = vec2(0.28, 0.93);
uniform float golden_crest_mix : hint_range(0.0, 1.0) = 0.56;
// No entardecer a luz cabe numa rampa mais ampla, sem chapar a crista que está de frente ao sol.
uniform float golden_light_shoulder : hint_range(0.86, 1.2) = 1.04;
uniform float golden_fold_mix : hint_range(0.0, 1.0) = 0.40;
uniform float golden_cloud_fill : hint_range(0.0, 1.0) = 0.86;
uniform vec3 cloud_sunset_lit_color : source_color = vec3(1.0, 0.62, 0.42);
uniform vec3 cloud_sunset_shade_color : source_color = vec3(0.45, 0.34, 0.52);
uniform vec3 storm_belly_color : source_color = vec3(0.035, 0.04, 0.06);
uniform vec3 storm_ridge_color : source_color = vec3(0.25, 0.27, 0.34);
uniform vec3 storm_horizon_color : source_color = vec3(0.3, 0.33, 0.4);
uniform vec3 storm_flash_color : source_color = vec3(0.78, 0.84, 1.0);
uniform vec3 moon_color : source_color = vec3(0.92, 0.94, 1.0);
uniform vec3 warm_star_color : source_color = vec3(1.0, 0.82, 0.6);
uniform vec3 cool_star_color : source_color = vec3(0.72, 0.84, 1.0);
uniform vec3 orb_color : source_color = vec3(1.0, 0.78, 0.5);

// Tempo de jogo em segundos (global de project.godot, day_night_cycle.gd escreve a cada quadro).
global uniform float sky_time;
// Tempestade (Storm): 0 céu aberto, 1 nuvem preta fechada; clarão do raio (xyz rumo, w força). São
// globais para não refazer a radiância a cada quadro: quem escurece a luz ambiente é o script.
global uniform float storm_amount;
global uniform vec4 storm_flash;

// Estado do céu (day_night_cycle.gd escreve quando muda o bastante para aparecer).
uniform vec3 sun_direction = vec3(0.0, 0.7, 0.7);
uniform vec3 moon_direction = vec3(0.0, -0.7, -0.7);
uniform float day_amount : hint_range(0.0, 1.0) = 1.0;
uniform float twilight_amount : hint_range(0.0, 1.0) = 0.0;
uniform float solar_eclipse : hint_range(0.0, 1.0) = 0.0;
uniform float lunar_eclipse : hint_range(0.0, 1.0) = 0.0;
// Estrela cadente: xyz = direção da cabeça / da ponta da cauda, w = brilho (0 = vaga livre).
uniform int meteor_count = 0;
uniform vec4 meteor_heads[METEOR_SLOTS];
uniform vec4 meteor_tails[METEOR_SLOTS];

uniform float sun_size : hint_range(0.0, 0.2) = 0.052;
uniform float moon_size : hint_range(0.0, 0.2) = 0.03;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.48;
// Quanto o céu gira as nuvens por segundo de jogo (radianos); as altas andam mais.
uniform float cloud_drift = 0.0007;
uniform float cirrus_amount : hint_range(0.0, 1.0) = 0.22;
uniform float raft_amount : hint_range(0.0, 1.0) = 0.95;
uniform float star_density : hint_range(0.0, 1.0) = 0.9;
// Redemoinho de estrelas: centro (ao norte, ~54° de altura, longe do caminho da lua), quanto os
// braços enrolam, achatamento, nitidez dos braços e até onde vão (ângulo em radianos do centro).
uniform vec3 swirl_center = vec3(-0.3, 0.8, -0.5);
uniform float swirl_twist : hint_range(0.0, 6.0) = 3.0;
uniform float swirl_squash : hint_range(0.5, 3.0) = 1.5;
uniform float swirl_arm_sharpness : hint_range(1.0, 30.0) = 5.0;
uniform float swirl_reach : hint_range(0.5, 3.0) = 1.8;
// Astro dourado parado na ponta de dentro do braço quente.
uniform vec3 orb_direction = vec3(-0.548, 0.787, -0.282);
uniform float orb_size : hint_range(0.0, 0.05) = 0.018;
// Além deste ângulo (radianos) do centro da lua o brilho dela é menor que 1e-5: nem calcula.
uniform float moon_reach = 0.3;


// Hash inteiro da célula (exato): o hash de ponto flutuante dava valores diferentes para o mesmo canto
// visto de células vizinhas, e as bordas das células apareciam como riscos retos nas nuvens.
uint hash_cell(uvec3 cell) {
	cell = cell * 1664525u + 1013904223u;
	cell.x += cell.y * cell.z;
	cell.y += cell.z * cell.x;
	cell.z += cell.x * cell.y;
	cell ^= cell >> 16u;
	cell.x += cell.y * cell.z;
	cell.y += cell.z * cell.x;
	cell.z += cell.x * cell.y;

	return cell.x ^ cell.y ^ cell.z;
}


float hash_uvec3(uvec3 cell) {
	return float(hash_cell(cell) >> 8u) / 16777216.0;
}


float hash_3d(vec3 point) {
	return hash_uvec3(uvec3(ivec3(floor(point))));
}


float value_noise_3d(vec3 point) {
	uvec3 base = uvec3(ivec3(floor(point)));
	vec3 blend = fract(point);

	blend = blend * blend * (3.0 - 2.0 * blend);

	return mix(
		mix(
			mix(hash_uvec3(base), hash_uvec3(base + uvec3(1u, 0u, 0u)), blend.x),
			mix(hash_uvec3(base + uvec3(0u, 1u, 0u)), hash_uvec3(base + uvec3(1u, 1u, 0u)), blend.x),
			blend.y),
		mix(
			mix(hash_uvec3(base + uvec3(0u, 0u, 1u)), hash_uvec3(base + uvec3(1u, 0u, 1u)), blend.x),
			mix(hash_uvec3(base + uvec3(0u, 1u, 1u)), hash_uvec3(base + uvec3(1u, 1u, 1u)), blend.x),
			blend.y),
		blend.z);
}


float fractal_noise(vec3 point, int octaves) {
	float total = 0.0;
	float amplitude = 0.5;

	for (int octave = 0; octave < octaves; octave++) {
		total += amplitude * value_noise_3d(point);
		point = point * 2.03 + vec3(1.7, 9.2, 3.1);
		amplitude *= 0.5;
	}

	return total;
}


// Hora dourada: 1 com o sol baixo, 0 com ele alto ou já posto.
float golden_share() {
	return smoothstep(0.44, 0.16, sun_direction.y) * smoothstep(-0.14, 0.02, sun_direction.y);
}


float share_toward_sun(vec3 direction) {
	return max(dot(normalize(direction.xz + 0.0001), normalize(sun_direction.xz + 0.0001)), 0.0);
}


vec3 three_tones(vec3 horizon, vec3 middle, vec3 zenith, float height) {
	return mix(mix(horizon, middle, smoothstep(0.0, 0.3, height)), zenith, smoothstep(0.12, 0.85, height));
}


vec3 sky_gradient(vec3 direction, float sun_height) {
	float height = clamp(direction.y, 0.0, 1.0);
	float golden = golden_share();
	float toward_sun = share_toward_sun(direction);
	vec3 day = three_tones(horizon_day_color, middle_day_color, zenith_day_color, height);
	vec3 gold = three_tones(horizon_golden_color, middle_golden_color, zenith_golden_color, height);
	vec3 night = mix(zenith_night_color, horizon_night_color, pow(1.0 - height, 2.8));
	float sun_horizon = pow(1.0 - height, 4.5) * pow(toward_sun, 3.0) * day_amount * (1.0 - solar_eclipse);
	float sunset_band = pow(1.0 - height, 6.5);
	float sunset_glow = twilight_amount * sunset_band * (0.25 + 0.75 * toward_sun * toward_sun);
	// Mais calor junto ao sol, sem perder o dourado e o horizonte quente do lado oposto.
	float gold_direction = mix(golden_sky_fill, 1.0, toward_sun * toward_sun);
	vec3 color = mix(night, mix(day, gold, golden * gold_direction), day_amount);

	color = mix(color, sun_horizon_glow_color, clamp(sun_horizon * mix(0.3, 0.6, golden), 0.0, 0.6));
	color = mix(color, sunset_color * mix(0.45, 1.0, day_amount), clamp(sunset_glow, 0.0, 1.0));

	return color * (1.0 - 0.8 * solar_eclipse);
}


vec3 sun_disc(vec3 direction) {
	if (sun_direction.y <= -0.02) {
		return vec3(0.0);
	}

	float angle = acos(clamp(dot(direction, sun_direction), -1.0, 1.0));
	float soft_disc = 1.0 - smoothstep(sun_size * 0.58, sun_size * 1.18, angle);
	float inner_bloom = exp(-angle * 22.0) * 0.75;
	float mid_bloom = exp(-angle * 7.5) * 0.34;
	float wide_bloom = exp(-angle * 2.8) * 0.14;
	float corona = solar_eclipse * exp(-abs(angle - sun_size * 0.75) * 55.0) * 2.2;
	float covered = solar_eclipse * (1.0 - smoothstep(sun_size * 0.72, sun_size * 0.82, angle));
	float above_horizon = smoothstep(-0.02, 0.03, sun_direction.y);
	vec3 core_tint = mix(sun_color, vec3(1.0, 0.99, 0.96), 0.6);
	vec3 disc_part = core_tint * (soft_disc * 3.6 * (1.0 - covered) + inner_bloom * (1.0 - solar_eclipse));
	vec3 halo_part = sun_color * ((mid_bloom + wide_bloom) * (1.0 - solar_eclipse) + corona);

	return (disc_part + halo_part) * above_horizon;
}


vec3 moon_disc(vec3 direction, float night_amount) {
	if (moon_direction.y <= -0.02 || dot(direction, moon_direction) < cos(moon_reach)) {
		return vec3(0.0);
	}

	float angle = acos(clamp(dot(direction, moon_direction), -1.0, 1.0));
	float disc = 1.0 - smoothstep(moon_size * 0.92, moon_size, angle);
	vec3 surface_point = (direction - moon_direction) / moon_size;
	float maria = smoothstep(0.45, 0.7, fractal_noise(surface_point * 2.5 + vec3(3.0), 3));
	vec3 lit = moon_color * (1.0 - 0.35 * maria);
	vec3 blood = vec3(0.55, 0.16, 0.08) * (0.7 - 0.25 * maria);
	float glow = exp(-angle * 40.0) * 0.18;
	float above_horizon = smoothstep(-0.02, 0.03, moon_direction.y);

	return mix(lit, blood, lunar_eclipse) * above_horizon * (disc * 1.6 + glow * (1.0 - 0.7 * lunar_eclipse)) * night_amount;
}


// Redemoinho de estrelas: dois braços em espiral logarítmica em volta de swirl_center, medidos pelo
// ângulo até o centro (achatado em swirl_squash), por isso os braços passam do zênite e descem do
// outro lado do céu. Devolve (densidade do braço 0..1, quanto é o braço quente 0..1).
vec2 star_swirl(vec3 direction) {
	vec3 center = normalize(swirl_center);
	vec3 side = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
	vec3 rise = cross(side, center);
	vec2 plane = vec2(dot(direction, side), dot(direction, rise));
	vec2 squashed = plane * vec2(1.0, swirl_squash);
	float angle_to_center = atan(length(plane), dot(direction, center));
	float radius = max(angle_to_center * length(squashed) / max(length(plane), 0.0001), 0.001);
	float arm_phase = atan(squashed.y, squashed.x) - swirl_twist * log(radius);
	float arm = pow(0.5 + 0.5 * cos(2.0 * arm_phase), swirl_arm_sharpness);
	float reach = smoothstep(0.18, 0.38, radius) * (1.0 - smoothstep(swirl_reach * 0.6, swirl_reach, radius));
	float clumps = smoothstep(0.25, 0.75, value_noise_3d(direction * 9.0));
	float warmth = smoothstep(-0.35, 0.35, cos(arm_phase));

	return vec2(arm * reach * mix(0.45, 1.0, clumps), warmth);
}


// Raio de difração: forte e fino no eixo, apagando até spike_length (em células) da estrela.
float diffraction_ray(float along, float across, float spike_length, float ray_width) {
	float fade = 1.0 - smoothstep(0.0, spike_length, abs(along));

	return fade * fade * exp(-abs(across) / ray_width);
}


// Face do cubo que a direção atravessa: colunas = eixo da face (com sinal), eixo u, eixo v.
mat3 cube_face_axes(vec3 direction) {
	vec3 magnitude = abs(direction);
	vec3 side = sign(direction);

	if (magnitude.x >= magnitude.y && magnitude.x >= magnitude.z) {
		return mat3(vec3(side.x, 0.0, 0.0), vec3(0.0, 0.0, 1.0), vec3(0.0, 1.0, 0.0));
	}

	if (magnitude.y >= magnitude.z) {
		return mat3(vec3(0.0, side.y, 0.0), vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0));
	}

	return mat3(vec3(0.0, 0.0, side.z), vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0));
}


// Uma camada de estrelas em células de ângulo igual sobre as faces do cubo (cada célula cobre quase o
// mesmo pedaço do céu, a borda da face cai na borda da célula): no máximo uma estrela por célula,
// parada no céu, sem tremer. A chance soma o campo ralo e o braço do redemoinho medido na estrela;
// tamanho, brilho e cor (quente ou fria, puxada pela cor do braço) vêm do hash da célula. Estrelas
// com raios de difração ficam longe da borda da célula para o raio não ser cortado.
vec3 star_layer(vec3 direction, mat3 face, vec2 face_angles, float cells_per_face, float field_chance, float swirl_chance, float star_radius, float spike_length, float brightness) {
	float cells_per_radian = cells_per_face / (0.5 * PI);
	vec2 cell = floor(face_angles * cells_per_radian);
	vec3 cell_key = vec3(cell, dot(face[0], vec3(1.0, 3.0, 9.0)) * 1000.0 + cells_per_face);
	float chance = hash_3d(cell_key);

	if (chance < 1.0 - (field_chance + swirl_chance) * star_density) {
		return vec3(0.0);
	}

	// Célula de ângulo igual mede 0,71 a 1 do ângulo nominal: a folga cobre o pior caso.
	float margin = min(max(star_radius, spike_length) * 1.42, 0.49);
	vec2 jitter = vec2(hash_3d(cell_key + 11.0), hash_3d(cell_key + 23.0));
	vec2 star_angles = (cell + margin + jitter * (1.0 - 2.0 * margin)) / cells_per_radian;
	vec2 star_plane = tan(star_angles);
	vec3 star_direction = normalize(face[0] + face[1] * star_plane.x + face[2] * star_plane.y);
	float plane_stretch = 1.0 + dot(star_plane, star_plane);
	float cell_area = (1.0 + star_plane.x * star_plane.x) * (1.0 + star_plane.y * star_plane.y) / pow(plane_stretch, 1.5);
	vec2 swirl = star_swirl(star_direction);
	float has_star = step(1.0 - (field_chance + swirl_chance * swirl.x) * star_density * cell_area, chance);
	vec3 offset = (direction - star_direction) * cells_per_radian;
	// Raios na vertical e na horizontal do céu; o desvio mínimo só evita divisão por zero no zênite.
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), star_direction) + vec3(0.0, 0.0, 0.0001));
	vec2 flat_offset = vec2(dot(offset, across), dot(offset, cross(star_direction, across)));
	vec2 diagonal_offset = vec2(flat_offset.x + flat_offset.y, flat_offset.x - flat_offset.y) * 0.7071;
	float size_roll = hash_3d(cell_key + 51.0);
	float radius = star_radius * mix(0.55, 1.0, size_roll);
	float distance_to_star = length(flat_offset);
	float core = smoothstep(radius, radius * 0.35, distance_to_star);
	float halo = exp(-3.0 * distance_to_star / radius) * 0.5;
	float ray_width = radius * 0.1;
	float spikes = 0.0;
	float twinkle = 0.8 + 0.2 * sin(sky_time * (1.5 + 3.0 * hash_3d(cell_key + 7.0)) + chance * 40.0);
	float warmth = clamp(swirl.x * (swirl.y - 0.5) * 1.6 + hash_3d(cell_key + 63.0), 0.0, 1.0);
	vec3 tint = mix(cool_star_color, warm_star_color, warmth);
	float shine = brightness * mix(0.3, 1.0, size_roll * size_roll) * (1.0 + 0.5 * swirl.x);

	if (spike_length > 0.0) {
		spikes = diffraction_ray(flat_offset.x, flat_offset.y, spike_length, ray_width)
			+ diffraction_ray(flat_offset.y, flat_offset.x, spike_length, ray_width)
			+ 0.3 * diffraction_ray(diagonal_offset.x, diagonal_offset.y, spike_length * 0.45, ray_width)
			+ 0.3 * diffraction_ray(diagonal_offset.y, diagonal_offset.x, spike_length * 0.45, ray_width);
	}

	return tint * shine * twinkle * has_star * (core + halo + spikes * 0.8);
}


// Astro dourado: disco creme com halo laranja, menor que a lua.
vec3 swirl_orb(vec3 direction) {
	float angle = acos(clamp(dot(direction, normalize(orb_direction)), -1.0, 1.0));
	float disc = smoothstep(orb_size, orb_size * 0.8, angle);
	float glow = exp(-2.0 * angle / orb_size) * 1.4 + exp(-angle * 30.0) * 0.08;

	return orb_color * (disc * 3.0 + glow);
}


vec3 night_sky(vec3 direction, float night_amount) {
	if (night_amount <= 0.0 || direction.y <= 0.0) {
		return vec3(0.0);
	}

	mat3 face = cube_face_axes(direction);
	vec2 face_plane = vec2(dot(direction, face[1]), dot(direction, face[2])) / dot(direction, face[0]);
	vec2 face_angles = atan(face_plane);
	// Camadas (células por face, chance no campo, chance a mais no braço, raio e raio de difração em
	// células, brilho): poeira fina, estrelas médias com halo, brilhantes com raios e raros faróis.
	vec3 dust_stars = star_layer(direction, face, face_angles, 174.0, 0.06, 0.9, 0.15, 0.0, 0.7);
	vec3 medium_stars = star_layer(direction, face, face_angles, 68.0, 0.009, 0.55, 0.11, 0.0, 1.8);
	vec3 bright_stars = star_layer(direction, face, face_angles, 16.0, 0.012, 0.92, 0.04, 0.17, 4.0);
	vec3 beacon_stars = star_layer(direction, face, face_angles, 4.0, 0.0, 0.8, 0.015, 0.165, 8.0);
	float horizon_fade = smoothstep(0.0, 0.18, direction.y);

	return (dust_stars + medium_stars + bright_stars + beacon_stars + swirl_orb(direction))
		* night_amount * horizon_fade;
}


// Um cúmulo do atlas visto naquela direção: rgb iluminado, a = quanto tapa.
vec4 painted_cloud(vec3 direction, vec4 place, vec2 texel_step, vec3 lit_color, vec3 shade_color, float golden, float cloud_gold) {
	float turn = place.x * TAU + sky_time * cloud_drift * (0.6 + 1.6 * place.y);
	float middle = place.y + place.z * (0.25 - CLOUD_BELLY * 0.5);
	vec3 center = vec3(cos(turn) * cos(middle), sin(middle), sin(turn) * cos(middle));
	float ahead = dot(direction, center);

	if (ahead < 0.6) {
		return vec4(0.0);
	}

	vec3 across = vec3(-sin(turn), 0.0, cos(turn));
	vec3 upward = cross(across, center);
	vec2 plane = vec2(dot(direction, across), dot(direction, upward)) / ahead;
	vec2 uv = plane / vec2(place.z, -place.z * 0.5) + 0.5;

	if (any(lessThan(uv, vec2(0.004))) || any(greaterThan(uv, vec2(0.996)))) {
		return vec4(0.0);
	}

	bool is_mirrored = place.w > 99.0;
	float tile = is_mirrored ? place.w - 100.0 : place.w;

	uv.x = is_mirrored ? 1.0 - uv.x : uv.x;

	vec2 atlas_uv = (vec2(mod(tile, CLOUD_ATLAS.x), floor(tile / CLOUD_ATLAS.x)) + uv) / CLOUD_ATLAS;
	float level = max(log2(texel_step.x / place.z * 1024.0), 0.0);
	vec4 deep = textureLod(clouds_deep, atlas_uv, level);

	if (deep.a <= 0.004) {
		return vec4(0.0);
	}

	vec4 side = textureLod(clouds_side, atlas_uv, level);
	// O sol nos eixos do desenho; os quadrados somam 1, então a luz não muda de força com o rumo.
	vec3 sun = vec3(dot(sun_direction, across), dot(sun_direction, upward), dot(sun_direction, center));

	sun.x = is_mirrored ? -sun.x : sun.x;

	vec3 share = sun * sun;
	float light = (sun.x > 0.0 ? side.r : side.g) * share.x
		+ (sun.y > 0.0 ? side.b : side.a) * share.y
		+ (sun.z > 0.0 ? deep.g : deep.r) * share.z;
	// Na hora dourada, ilumina a crista sem perder a luz direcional gravada nos atlas.
	// Um intervalo maior evita transformar as dobras e os volumes em manchas chapadas.
	float crest = side.b * 0.75 + (sun.x > 0.0 ? side.r : side.g) * 0.3 + deep.r * 0.2;

	light = mix(light, smoothstep(golden_crest.x, golden_crest.y, crest), golden * golden_crest_mix);

	float toward_sun = max(dot(direction, sun_direction), 0.0);
	// Contra o sol a borda fina acende.
	float rim = (1.0 - deep.a * deep.a) * 0.6 + deep.g * 0.7;

	light = smoothstep(0.02, mix(0.86, golden_light_shoulder, golden), light) + pow(toward_sun, 6.0) * rim * 0.7;

	vec3 color = mix(shade_color * (0.72 + 0.36 * deep.b), lit_color, clamp(light, 0.0, 1.0));

	float fold = clamp(1.0 - abs(light * 2.0 - 0.9), 0.0, 1.0);

	color = mix(color, cloud_golden_middle_color, fold * golden_fold_mix * cloud_gold * day_amount);
	color += lit_color * max(light - 1.0, 0.0) * 0.6;

	return vec4(color, deep.a);
}


// Fiapos altos e ralos, esticados pelo vento.
float cirrus(vec3 direction) {
	if (cirrus_amount <= 0.0 || direction.y < 0.12) {
		return 0.0;
	}

	vec2 plane = direction.xz / (direction.y + 0.3) + vec2(sky_time * 0.0012, 0.0);
	vec3 stretched = vec3(plane.x * 1.1 + plane.y * 0.5, plane.y * 4.2, 0.0);
	float veil = fractal_noise(stretched + value_noise_3d(vec3(plane * 1.3, 4.0)) * 1.5, 3);

	return smoothstep(0.42, 0.8, veil) * smoothstep(0.12, 0.45, direction.y) * cirrus_amount;
}


// Bancos baixos de nuvem recortada, em fileiras esticadas pelo vento, com farrapos soltos na ponta.
// rgb iluminado, a = quanto tapa.
vec4 cloud_rafts(vec3 direction, vec3 lit_color, vec3 shade_color) {
	if (raft_amount <= 0.0 || direction.y < 0.1) {
		return vec4(0.0);
	}

	// O plano gira para as fileiras correrem na diagonal do horizonte.
	vec2 flat_plane = direction.xz / (direction.y + 0.12);
	vec2 plane = vec2(flat_plane.x * 0.8 + flat_plane.y * 0.6, flat_plane.y * 0.8 - flat_plane.x * 0.6);

	plane.x += sky_time * 0.0016;

	// Onde há banco: poucos, longe um do outro.
	float field = value_noise_3d(vec3(plane * vec2(0.45, 0.8), 9.0));
	float reach = smoothstep(0.54, 0.8, field) * smoothstep(0.1, 0.2, direction.y);

	if (reach <= 0.0) {
		return vec4(0.0);
	}

	vec2 rows = plane * vec2(2.2, 5.0);
	float puffs = value_noise_3d(vec3(plane * vec2(9.0, 13.0), 5.0)) * 0.6 + value_noise_3d(vec3(plane * vec2(21.0, 27.0), 7.0)) * 0.4;
	float body = fractal_noise(vec3(rows + (puffs - 0.5) * 0.22, 2.0), 3) + 0.06 + (puffs - 0.5) * 0.16;
	float need = mix(0.8, 0.5, reach);
	float cover = smoothstep(need, need + 0.03, body);
	// Miolo branco, com a sombra azulada nas dobras e na borda mais fina.
	float light = clamp(0.45 + (body - need) * 3.0 + (puffs - 0.5) * 0.7, 0.0, 1.0);

	return vec4(mix(shade_color, lit_color, light), cover * raft_amount);
}


vec4 cloud_layer(vec3 direction, vec2 texel_step) {
	if (cloud_coverage <= 0.0 || direction.y <= -0.02) {
		return vec4(0.0);
	}

	float golden = golden_share();
	// A crista continua dourada mesmo longe do sol; o relevo dá a sombra fria das dobras.
	float cloud_gold = golden * mix(golden_cloud_fill, 1.0, share_toward_sun(direction));
	vec3 lit_color = mix(cloud_lit_color, cloud_golden_lit_color, cloud_gold);
	vec3 shade_color = mix(cloud_shade_color, cloud_golden_shade_color, cloud_gold);
	float low_sun = twilight_amount * smoothstep(0.12, 0.0, sun_direction.y);

	lit_color = mix(lit_color, cloud_sunset_lit_color, low_sun);
	shade_color = mix(shade_color, cloud_sunset_shade_color, low_sun);

	vec3 night_cloud = vec3(0.03, 0.055, 0.12) + moon_color * 0.03;

	lit_color = mix(night_cloud * 1.3, lit_color, day_amount) * (1.0 - 0.75 * solar_eclipse);
	shade_color = mix(night_cloud * 0.7, shade_color, day_amount) * (1.0 - 0.75 * solar_eclipse);

	float veil = cirrus(direction);
	vec4 covering = vec4(mix(shade_color, lit_color, 0.8) * veil, veil);
	vec4 raft = cloud_rafts(direction, lit_color, shade_color);

	covering.rgb = mix(covering.rgb, raft.rgb, raft.a);
	covering.a = 1.0 - (1.0 - covering.a) * (1.0 - raft.a);

	// O ar no caminho lava a base das nuvens do fundo na cor do horizonte.
	float air = exp(-max(direction.y, 0.0) * 9.0);
	vec3 air_color = sky_gradient(vec3(direction.x, 0.0, direction.z), sun_direction.y);

	for (int index = 0; index < CLOUD_COUNT; index++) {
		float shown = clamp(cloud_coverage * 38.0 - float(index), 0.0, 1.0);
		vec4 place = CLOUDS[index];

		if (shown <= 0.0) {
			break;
		}

		vec4 cloud = painted_cloud(direction, place, texel_step, lit_color, shade_color, golden, cloud_gold);
		float haze = air * (index < 6 ? 0.75 : 0.5) * mix(1.0, 0.5, golden);

		cloud.a *= shown;
		covering.rgb = mix(covering.rgb, mix(cloud.rgb, air_color, haze), cloud.a);
		covering.a = 1.0 - (1.0 - covering.a) * (1.0 - cloud.a);
	}

	covering *= smoothstep(-0.02, 0.03, direction.y);

	return covering;
}


// Teto de nuvem do temporal: rolos escuros que correm depressa, mais claros rente ao horizonte, e
// acesos por dentro no rumo do raio. a = quanto tapa o céu.
vec4 storm_ceiling(vec3 direction) {
	if (storm_amount <= 0.0) {
		return vec4(0.0);
	}

	vec2 plane = direction.xz / (max(direction.y, 0.0) + 0.16) * 1.1 + vec2(0.05, 0.02) * sky_time;
	float churn = sky_time * 0.04;
	float warp = value_noise_3d(vec3(plane * 0.7, churn));
	float rolls = fractal_noise(vec3(plane + warp * 0.9, churn), CLOUD_OCTAVES);
	float billow = smoothstep(0.34, 0.62, rolls);
	float low = pow(1.0 - clamp(direction.y, 0.0, 1.0), 5.0);
	vec3 color = mix(storm_belly_color, storm_ridge_color, billow);
	float toward_bolt = max(dot(direction, storm_flash.xyz), 0.0);
	float lit = storm_flash.w * (0.12 + pow(toward_bolt, 6.0) * 1.5) * mix(0.35, 1.0, billow);
	// Fecha de baixo para cima e pelos rolos mais grossos primeiro.
	float closing = smoothstep(0.0, 0.35, storm_amount * 1.5 - 0.5 + rolls * 0.5 + low * 0.2);

	color = mix(color, storm_horizon_color, low * 0.6) * mix(0.16, 1.0, day_amount);
	color += storm_flash_color * lit;

	return vec4(color, closing * smoothstep(0.0, 0.12, storm_amount));
}


float meteor_streak(vec3 direction, vec4 head, vec4 tail) {
	vec3 head_direction = normalize(head.xyz);
	vec3 tail_direction = normalize(tail.xyz);
	vec3 path = head_direction - tail_direction;
	float path_length = max(length(path), 0.0001);
	float along = clamp(dot(direction - tail_direction, path) / (path_length * path_length), 0.0, 1.0);
	vec3 closest = tail_direction + path * along;
	float width = 0.0005 + 0.0011 * along;
	float distance_to_line = length(direction - closest);
	float line = smoothstep(width, 0.0, distance_to_line) + 0.25 * smoothstep(width * 3.0, 0.0, distance_to_line);

	return line * along * along * head.w * 2.0 * step(0.0, direction.y);
}


void sky() {
	vec3 direction = normalize(EYEDIR);
	float night_amount = clamp(1.0 - day_amount * 1.6, 0.0, 1.0);

	if (AT_HALF_RES_PASS) {
		vec4 storm = vec4(0.0);

		// Um pouco abaixo do horizonte também: a ampliação mistura os pontos vizinhos.
		if (!AT_CUBEMAP_PASS && direction.y > -0.05) {
			storm = storm_ceiling(direction);
		}

		COLOR = storm.rgb * storm.a;
		ALPHA = storm.a;
	} else {
		// Radianos por ponto da tela, para o nível de detalhe do atlas das nuvens.
		vec2 texel_step = vec2(max(length(dFdx(direction)), length(dFdy(direction))));
		vec3 color = sky_gradient(direction, sun_direction.y);
		vec4 clouds = cloud_layer(direction, texel_step);

		if (AT_CUBEMAP_PASS) {
			color = color * (1.0 - clouds.a) + clouds.rgb;
		} else if (direction.y >= -0.02) {
			vec3 heavens = night_sky(direction, night_amount + solar_eclipse * 0.6);
			vec4 storm = HALF_RES_COLOR;
			float meteors = 0.0;
			int active_meteors = min(meteor_count, METEOR_SLOTS);
			// De noite a nuvem é só um vulto: deixa passar a maior parte das estrelas.
			float cover = clouds.a * (1.0 - 0.55 * night_amount);

			for (int slot = 0; slot < active_meteors; slot++) {
				if (meteor_heads[slot].w > 0.0) {
					meteors += meteor_streak(direction, meteor_heads[slot], meteor_tails[slot]);
				}
			}

			color += heavens + moon_disc(direction, max(night_amount, 0.35)) + sun_disc(direction);
			color += vec3(1.0, 0.95, 0.85) * meteors;
			color = color * (1.0 - cover) + clouds.rgb * (1.0 - 0.55 * night_amount);
			color = color * (1.0 - storm.a) + storm.rgb;
		}

		if (direction.y < 0.0) {
			vec3 ground = mix(color, ground_color, 0.55) * mix(0.08, 1.0, day_amount);

			color = mix(color, ground, smoothstep(0.0, -0.35, direction.y));
		}

		COLOR = color;
	}
}
