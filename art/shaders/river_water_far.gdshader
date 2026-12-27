shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// A água dos rios e lagos ao longe (WildsChunkView troca por ela a partir de WATER_DETAIL_DISTANCE):
// a mesma cor em faixas, correnteza e espuma da corredeira do river_water.gdshader, mas sem ler a
// tela nem a profundidade. Opaca: com só ela à vista, o quadro não paga a cópia da tela. A coluna de
// água vem de far_column (de longe não se vê o fundo de perto) e o fundo, de far_floor_color. No lago
// grande a coluna sai da distância à margem (great_lake): raso claro, espuma na beira, fundo azul.

const int MAX_CRATERS = 16;
// Praia do lago: metros de fundo por metro andado para dentro, e o fundo (WildsGreatLake).
const float SHORE_SLOPE = 0.08;
const float ISLAND_SLOPE = 0.3;
const float LAKE_DEPTH = 6.0;

#include "res://art/shaders/water_glitter.gdshaderinc"

uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D band_ramp : source_color, filter_linear;

group_uniforms body;
uniform vec3 absorption = vec3(0.55, 0.16, 0.08);
uniform float band_density : hint_range(0.05, 4.0) = 0.9;
uniform float band_count : hint_range(2.0, 6.0) = 4.0;
uniform float deep_opacity : hint_range(0.0, 1.0) = 0.92;
uniform float band_brightness : hint_range(0.2, 3.0) = 1.25;
uniform vec3 shallow_tint : source_color = vec3(0.86, 1.0, 0.94);
// Profundidade típica só para malhas sem a coordenada de perfil (e fora do lago grande).
uniform float far_column : hint_range(0.1, 12.0) = 1.4;

// Lago grande: centro x e z, raio e raio da ilha (0: não há).
uniform vec4 great_lake = vec4(0.0);
// Furo redondo onde os pedaços carregados já desenham a água deles: centro x e z, raio (FarLake).
instance uniform vec3 hole = vec3(0.0);

group_uniforms surface;
uniform float ripple_scale = 0.22;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.4;
uniform vec2 ambient_drift = vec2(0.05, 0.03);
uniform float flow_max_speed = 5.0;
uniform float flow_cycle_seconds : hint_range(0.5, 6.0) = 2.4;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.06;

group_uniforms foam;
uniform vec3 foam_color : source_color = vec3(0.96, 1.0, 1.0);
uniform vec3 foam_edge_color : source_color = vec3(0.22, 0.5, 0.58);
uniform float foam_scale = 0.35;
uniform float shore_foam_width : hint_range(0.05, 2.0) = 0.55;
uniform float shore_foam_amount : hint_range(0.0, 1.0) = 0.85;
uniform float rapids_start : hint_range(0.0, 1.0) = 0.42;
uniform float rapids_amount : hint_range(0.0, 1.0) = 0.8;
uniform float foam_outline : hint_range(0.0, 0.3) = 0.07;
uniform float sunlight : hint_range(0.0, 1.0) = 1.0;

group_uniforms craters;
uniform vec3 crater_circles[MAX_CRATERS];
uniform int crater_count = 0;

varying vec3 world_position;
varying vec4 flow_data;
varying vec2 water_profile;
varying float water_floor_depth;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow_data = COLOR;
	water_profile = UV2;
	water_floor_depth = UV.x;
}

bool is_inside_crater(vec2 position) {
	for (int index = 0; index < min(crater_count, MAX_CRATERS); index++) {
		if (distance(position, crater_circles[index].xy) < crater_circles[index].z) {
			return true;
		}
	}

	return false;
}

vec2 flow_velocity(vec4 data) {
	vec2 direction = data.rg * 2.0 - 1.0;
	float speed = data.b * flow_max_speed;

	return mix(ambient_drift, direction * speed, smoothstep(0.0, 0.06, data.b));
}

// Uma camada só do mapa de fluxo (a de perto usa duas): de longe a troca de fase não aparece.
vec2 flowing_uv(vec2 position, float scale, vec2 velocity) {
	float phase = fract(TIME / flow_cycle_seconds);

	return position * scale - velocity * scale * phase * flow_cycle_seconds;
}

// Metros de água debaixo do ponto.
float column_at(vec2 point) {
	float from_center = distance(point, great_lake.xy);

	if (great_lake.z <= 0.0 || from_center > great_lake.z) {
		return profiled_column(water_profile, water_floor_depth, far_column);
	}

	float bank = (great_lake.z - from_center) * SHORE_SLOPE;
	float island = great_lake.w > 0.0 ? (from_center - great_lake.w) * ISLAND_SLOPE : LAKE_DEPTH;

	return clamp(min(bank, island), 0.0, LAKE_DEPTH);
}

void fragment() {
	if (hole.z > 0.0 && distance(world_position.xz, hole.xy) < hole.z) {
		discard;
	}

	if (flow_data.a > 0.5 && is_inside_crater(world_position.xz)) {
		discard;
	}

	vec2 velocity = flow_velocity(flow_data);
	float calm = 1.0 - 0.7 * smoothstep(12.0, 90.0, -VERTEX.z);
	vec2 slope = (texture(ripple_normal_a, flowing_uv(world_position.xz, ripple_scale, velocity)).xy * 2.0 - 1.0)
			* ripple_strength * 1.4 * calm;
	vec3 world_normal = normalize(vec3(-slope.x, 1.0, -slope.y));

	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);

	// Mesma conta de faixas da água de perto, com a coluna fixa no lugar da lida na tela.
	float column = column_at(world_position.xz);
	float body = 1.0 - exp(-band_density * column);
	float bands = max(band_count, 2.0);
	float band_index = min(floor(body * bands), bands - 1.0);
	float body_share = band_index / (bands - 1.0) * deep_opacity;
	vec3 band_color = texture(band_ramp, vec2((band_index + 0.5) / bands, 0.5)).rgb;

	float sheltered = sheltered_share(flow_data.a);

	if (sheltered > 0.5) {
		band_color = sheltered_color(foam_noise, world_position.xz, body);
		body_share = body * 0.8;
	}

	band_color = water_mood(band_color, sunlight);

	vec3 seen_floor = far_floor_color * exp(-absorption * column) * shallow_tint * max(sunlight, 0.25);

	float rapids_level = smoothstep(rapids_start, 1.0, flow_data.b) * rapids_amount;
	vec4 foam_sample = texture(foam_noise, flowing_uv(world_position.xz, foam_scale, velocity));
	float shore_level = shore_foam_level(column, foam_sample.g, shore_foam_width, shore_foam_amount, sheltered);
	float rapids_streaks = rapids_level > 0.01 ? streak_foam(foam_noise, world_position.xz, velocity, foam_scale) : 0.0;
	float foam_core = max(foam_cut(foam_sample.r, shore_level), foam_cut(rapids_streaks, rapids_level * 0.55));
	vec3 to_eye = CAMERA_POSITION_WORLD - world_position;
	float distance_to_eye = length(to_eye);

	if (sheltered < 0.5) {
		float crests = wave_crests(ripple_normal_a, world_position, distance_to_eye,
				1.0 - smoothstep(0.4, 2.2, column));

		foam_core = max(foam_core, 0.85 * mix(0.45, 1.0, sunlight) * crests);
	}

	float foam_halo = foam_cut(foam_sample.r, shore_level + foam_outline) * (1.0 - foam_core);
	float shore_fade = smoothstep(0.0, 0.18, column);
	float foam_matte = 1.0 - foam_core;

	EMISSION = mix(seen_floor, vec3(0.0), body_share) * (1.0 - max(foam_core, foam_halo * 0.7));
	EMISSION += sun_glitter(ripple_normal_a, world_position, to_eye / distance_to_eye, distance_to_eye, sunlight)
			* foam_matte * shore_fade;
	ALBEDO = mix(band_color * band_brightness * body_share, foam_edge_color, foam_halo * 0.7);
	ALBEDO = mix(ALBEDO, foam_color, foam_core);
	ROUGHNESS = roughness_base + foam_core * 0.8;
	SPECULAR = 0.6 * dusk_mirror(sunlight) * (1.0 - 0.75 * storm_amount) * shore_fade * foam_matte;
}
