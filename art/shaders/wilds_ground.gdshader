shader_type spatial;

// Chão pictórico do mundo gerado: relva na cor do bioma (cor do vértice) quebrada por manchas
// largas em pinceladas (verde-amarelado, verde fundo e tons quentes de sol), mosqueado médio,
// sugestão direcional de folhas de grama que entra onde o WildsGrass some (45 a 65 m), clareiras
// de terra, estradas de terra batida (UV.x = máscara de estrada), areia na margem (alfa do
// vértice) e rocha nas ladeiras íngremes. O relevo distante usa o mesmo shader com furo redondo.

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 rock_color : source_color = vec3(0.66, 0.59, 0.46);
uniform vec3 soil_color : source_color = vec3(0.44, 0.37, 0.24);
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
// y da normal: acima de rock_slope_start é relva, abaixo de rock_slope_full é rocha.
uniform float rock_slope_start = 0.8;
uniform float rock_slope_full = 0.62;
uniform float bare_patch_share : hint_range(0.0, 1.0) = 0.55;
uniform vec3 hole_center = vec3(0.0);
uniform float hole_radius = 0.0;

varying vec3 world_position;
varying vec3 world_normal;
varying float road_mask;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	road_mask = UV.x;
}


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


void fragment() {
	if (hole_radius > 0.0 && distance(world_position.xz, hole_center.xz) < hole_radius) {
		discard;
	}

	vec2 world_xz = world_position.xz;
	vec2 wind_axis = normalize(grass_streak_direction);
	vec2 across_axis = vec2(-wind_axis.y, wind_axis.x);
	float macro_primary = texture(detail_noise, world_xz * 0.0045 + vec2(0.13, 0.29)).r;
	float macro_secondary = texture(detail_noise, rotate_plane(world_xz, 0.65) * 0.0075 + vec2(0.57, 0.19)).r;
	float mid_mottle = texture(detail_noise, rotate_plane(world_xz, -0.45) * 0.024 + vec2(0.37, 0.61)).r;
	float fine = texture(detail_noise, world_xz * 0.17).r;
	vec2 streak_warp = vec2(mid_mottle - 0.5, macro_secondary - 0.5) * 0.18;
	vec2 streak_uv = vec2(dot(world_xz, wind_axis) * 0.08, dot(world_xz, across_axis) * 0.34) + streak_warp;
	float streak = texture(detail_noise, streak_uv).r;
	float camera_distance = length(world_position - CAMERA_POSITION_WORLD);
	float far_grass_fade = smoothstep(far_grass_from, far_grass_to, camera_distance);
	float streak_detail = 1.0 - smoothstep(180.0, 480.0, camera_distance);
	float bare_patch = smoothstep(0.68, 0.8, mid_mottle * (0.8 + 0.4 * fine)) * bare_patch_share;
	float steepness = 1.0 - smoothstep(rock_slope_full, rock_slope_start, world_normal.y + (fine - 0.5) * 0.1);
	// Estradas: máscara da UV + proteção por matiz quente para jamais esverdear terra batida.
	float earth_hue = smoothstep(0.03, -0.04, COLOR.g - COLOR.r);
	float road_weight = max(clamp(road_mask, 0.0, 1.0), earth_hue * (1.0 - COLOR.a));
	vec3 biome_color = pow(COLOR.rgb, vec3(2.2));
	vec3 variation = painterly_variation(macro_primary, macro_secondary, mid_mottle, fine);
	vec3 painted_meadow = biome_color * variation;
	vec3 distant_grass = far_grass_color(
		biome_color, variation, streak, fine, macro_primary, streak_detail
	);
	vec3 meadow = mix(painted_meadow, distant_grass, far_grass_fade * far_grass_strength);
	vec3 ground = mix(meadow, soil_color * (0.85 + 0.3 * fine), bare_patch * (1.0 - far_grass_fade * 0.4));
	vec3 road_ground = biome_color * mix(0.86, 1.12, fine * 0.65 + mid_mottle * 0.35);

	ground = mix(ground, road_ground, road_weight);
	ground = mix(ground, biome_color * (0.9 + 0.2 * fine), COLOR.a);
	ALBEDO = mix(ground, rock_color * (0.72 + 0.5 * macro_secondary * fine + 0.2 * fine), steepness);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
