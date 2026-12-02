// Cor do chão do mundo gerado, pintada: relva na cor do bioma (cor do vértice) quebrada por manchas
// largas em pinceladas (verde-amarelado, verde fundo e tons quentes de sol), mosqueado médio,
// sugestão direcional de folhas de grama que entra onde o WildsGrass some (45 a 65 m), clareiras de
// terra, estradas de terra batida, areia na margem e rocha nas ladeiras íngremes. Usada pelo chão
// dos pedaços (wilds_ground.gdshader) e pelo chão de cratera que toma o lugar dele
// (wilds_scar.gdshader), para os dois casarem na emenda.

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
global uniform float night_glow;
uniform vec3 rock_color : source_color = vec3(0.66, 0.59, 0.46);
uniform vec3 bare_soil_color : source_color = vec3(0.44, 0.37, 0.24);
// Paleta da grama (igual a art/shaders/grass_blades.gdshader) para a emenda além de 50 m.
uniform vec3 grass_root_color : source_color = vec3(0.09, 0.3, 0.07);
uniform vec3 grass_tip_color : source_color = vec3(0.42, 0.78, 0.16);
uniform vec3 grass_sun_tip_color : source_color = vec3(0.82, 0.92, 0.28);
// Relva de referência do campo (WildsChunkBuilder.MEADOW_GRASS), para escalar a paleta por bioma.
uniform vec3 meadow_reference_color : source_color = vec3(0.36, 0.66, 0.2);
// Manchas largas de cor sobre a relva: verde-amarelado, verde fundo e capim quente de sol.
uniform vec3 patch_yellow_green_tint = vec3(1.26, 1.16, 0.64);
uniform vec3 patch_deep_green_tint = vec3(0.66, 0.82, 0.68);
uniform vec3 patch_sun_dried_tint = vec3(1.3, 1.06, 0.64);
// Direção das pinceladas de grama distante (mesmo rumo do vento em grass_blades.gdshader).
uniform vec2 grass_streak_direction = vec2(0.8, 0.6);
// Faixa em metros onde a sugestão de grama distante entra para cobrir o sumiço do WildsGrass.
uniform float far_grass_from = 44.0;
uniform float far_grass_to = 66.0;
uniform float far_grass_strength : hint_range(0.0, 1.0) = 0.65;
// Faixa em metros do microdetalhe próximo (grãos de terra, pontinhos e micro-relevo).
uniform float near_detail_from = 10.0;
uniform float near_detail_to = 18.0;
uniform float near_detail_strength : hint_range(0.0, 1.0) = 0.85;
// Névoa atmosférica azul-lilás de altitude: mais espessa nos vales baixos, suave nos picos.
uniform vec3 haze_day_color : source_color = vec3(0.58, 0.67, 0.88);
uniform vec3 haze_night_color : source_color = vec3(0.03, 0.045, 0.09);
uniform float haze_start = 180.0;
uniform float haze_full = 2200.0;
uniform float haze_valley_height = 18.0;
uniform float haze_peak_height = 140.0;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.5;
// y da normal: acima de rock_slope_start é relva, abaixo de rock_slope_full é rocha.
uniform float rock_slope_start = 0.8;
uniform float rock_slope_full = 0.62;
uniform float bare_patch_share : hint_range(0.0, 1.0) = 0.55;


vec2 rotate_plane(vec2 point, float angle) {
	float cosine = cos(angle);
	float sine = sin(angle);

	return vec2(point.x * cosine - point.y * sine, point.x * sine + point.y * cosine);
}


// Variação pictórica de baixa e média frequência sobre a relva (multiplicador sobre o bioma).
vec3 painterly_variation(float macro_primary, float macro_secondary, float mid_mottle, float fine) {
	float yellow_patch = smoothstep(0.44, 0.78, macro_primary * 0.75 + mid_mottle * 0.25);
	float deep_patch = smoothstep(0.46, 0.8, (1.0 - macro_primary) * 0.65 + macro_secondary * 0.35);
	float warm_patch = smoothstep(0.58, 0.86, macro_secondary * 0.7 + mid_mottle * 0.3);
	vec3 tint = mix(vec3(1.0), patch_yellow_green_tint, yellow_patch * 0.55);

	tint = mix(tint, tint * patch_deep_green_tint, deep_patch * 0.5);
	tint = mix(tint, tint * patch_sun_dried_tint, warm_patch * 0.42);

	return tint * mix(0.88, 1.14, mid_mottle) * mix(0.93, 1.07, fine);
}


// Sugestão de folhas de grama ao longe na mesma paleta do grass_blades.gdshader, escalada ao bioma.
vec3 far_grass_color(
	vec3 biome_color,
	vec3 variation,
	float streak,
	float fine,
	float macro_primary,
	float detail_share
) {
	vec3 biome_tint = clamp(biome_color / max(meadow_reference_color, vec3(0.01)), vec3(0.25), vec3(2.2));
	float pattern = mix(streak, fine, 0.35);
	float blade_height = clamp(mix(0.55, pattern, detail_share), 0.0, 1.0);
	float sun_glint = smoothstep(0.54, 0.88, streak * 0.7 + macro_primary * 0.3);
	vec3 tip_mix = mix(grass_tip_color, grass_sun_tip_color, sun_glint * (0.28 + 0.32 * detail_share));
	vec3 canopy = mix(grass_root_color, tip_mix, smoothstep(0.18, 0.86, blade_height));
	vec3 soft_variation = mix(vec3(1.0), variation, 0.5);

	return canopy * biome_tint * soft_variation;
}


// Microdetalhe de perto (~15 m): grãos de solo entre tufos, pontinhos claros/escuros e leve
// sombreamento direcional de micro-relevo; some com a distância para manter o fundo limpo.
vec3 apply_near_detail(vec3 base_color, vec2 world_xz, float camera_distance, float grass_mask) {
	if (camera_distance >= near_detail_to || near_detail_strength <= 0.0) {
		return base_color;
	}

	float near_fade = (1.0 - smoothstep(near_detail_from, near_detail_to, camera_distance)) * near_detail_strength;

	// Longe o detalhe vale zero: sem as três leituras de textura (o chão de longe é meia tela).
	if (near_fade <= 0.0) {
		return base_color;
	}

	float micro_a = texture(detail_noise, world_xz * 1.15).r;
	float micro_b = texture(detail_noise, rotate_plane(world_xz, 1.1) * 2.65 + vec2(0.41, 0.73)).r;
	float micro_slope = texture(detail_noise, world_xz * 1.15 + vec2(0.06, 0.04)).r - micro_a;
	float soil_speck = smoothstep(0.62, 0.84, micro_a * 0.6 + micro_b * 0.4) * near_fade * grass_mask;
	float fleck = mix(1.0, mix(0.84, 1.16, smoothstep(0.2, 0.8, micro_b)), near_fade * 0.72);
	float relief = clamp(1.0 + micro_slope * 0.85 * near_fade, 0.85, 1.15);
	vec3 detailed = mix(base_color, bare_soil_color * 0.72, soil_speck * 0.42);

	return detailed * fleck * relief;
}


// Névoa atmosférica azul-lilás por altura: mais espessa nos vales distantes, respeitando a noite.
vec3 apply_distant_haze(vec3 base_color, vec3 point, float camera_distance) {
	float distance_share = smoothstep(haze_start, haze_full, camera_distance);
	float valley_share = 1.0 - smoothstep(haze_valley_height, haze_peak_height, point.y);
	float height_factor = mix(0.55, 1.15, valley_share);
	float haze_amount = clamp(distance_share * height_factor * haze_strength, 0.0, 0.76);
	vec3 haze_color = mix(haze_day_color, haze_night_color, night_glow);

	return mix(base_color, haze_color, haze_amount);
}


// ground_color: a cor do vértice do pedaço (relva do bioma; alfa = quanto é areia de margem).
// road_mask: 1 na estrada (UV.x do pedaço). camera_distance: metros até a câmera.
vec3 wilds_ground_albedo(vec3 point, vec3 up, vec4 ground_color, float road_mask, float camera_distance) {
	vec2 world_xz = point.xz;
	float macro_primary = texture(detail_noise, world_xz * 0.0045 + vec2(0.13, 0.29)).r;
	float macro_secondary = texture(detail_noise, rotate_plane(world_xz, 0.65) * 0.0075 + vec2(0.57, 0.19)).r;
	float mid_mottle = texture(detail_noise, rotate_plane(world_xz, -0.45) * 0.024 + vec2(0.37, 0.61)).r;
	float fine = texture(detail_noise, world_xz * 0.17).r;
	float far_grass_fade = smoothstep(far_grass_from, far_grass_to, camera_distance);
	float bare_patch = smoothstep(0.68, 0.8, mid_mottle * (0.8 + 0.4 * fine)) * bare_patch_share;
	float steepness = 1.0 - smoothstep(rock_slope_full, rock_slope_start, up.y + (fine - 0.5) * 0.1);
	// Estradas: máscara da UV + proteção por matiz quente para jamais esverdear terra batida.
	float earth_hue = smoothstep(0.03, -0.04, ground_color.g - ground_color.r);
	float road_weight = max(clamp(road_mask, 0.0, 1.0), earth_hue * (1.0 - ground_color.a));
	vec3 biome_color = pow(ground_color.rgb, vec3(2.2));
	vec3 variation = painterly_variation(macro_primary, macro_secondary, mid_mottle, fine);
	vec3 meadow = biome_color * variation;

	if (far_grass_fade > 0.0 && far_grass_strength > 0.0) {
		vec2 wind_axis = normalize(grass_streak_direction);
		vec2 across_axis = vec2(-wind_axis.y, wind_axis.x);
		vec2 streak_warp = vec2(mid_mottle - 0.5, macro_secondary - 0.5) * 0.18;
		vec2 streak_uv = vec2(dot(world_xz, wind_axis) * 0.08, dot(world_xz, across_axis) * 0.34) + streak_warp;
		float streak = texture(detail_noise, streak_uv).r;
		float streak_detail = 1.0 - smoothstep(180.0, 480.0, camera_distance);
		vec3 distant_grass = far_grass_color(
			biome_color, variation, streak, fine, macro_primary, streak_detail
		);

		meadow = mix(meadow, distant_grass, far_grass_fade * far_grass_strength);
	}

	vec3 ground = mix(meadow, bare_soil_color * (0.85 + 0.3 * fine), bare_patch * (1.0 - far_grass_fade * 0.4));
	vec3 road_ground = biome_color * mix(0.86, 1.12, fine * 0.65 + mid_mottle * 0.35);
	float grass_mask = (1.0 - road_weight) * (1.0 - ground_color.a) * (1.0 - steepness);

	ground = mix(ground, road_ground, road_weight);
	ground = mix(ground, biome_color * (0.9 + 0.2 * fine), ground_color.a);
	ground = mix(ground, rock_color * (0.72 + 0.5 * macro_secondary * fine + 0.2 * fine), steepness);
	ground = apply_near_detail(ground, world_xz, camera_distance, grass_mask);
	return apply_distant_haze(ground, point, camera_distance);
}
