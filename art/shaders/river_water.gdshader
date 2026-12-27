shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Água estilizada do mundo gerado (rios e lagos), um material só para todos os pedaços.
// Cor por absorção (Beer-Lambert) cortada em faixas chapadas, refração do fundo, correnteza por
// mapa de fluxo no vértice (duas fases que se alternam), espuma recortada (margem, pedra no rio,
// corredeira, anel de batida), cáusticas no fundo, reflexo do mundo marchado na profundidade da
// tela (cai no céu fora dela) e anéis de batida. Os parâmetros são os de WaterStyle.

const int MAX_CRATERS = 16;
const int REFLECTION_STEPS = 14;
const float MAX_RAY_LENGTH = 60.0;
const float MIN_MIRROR_WEIGHT = 0.01;

#include "res://art/shaders/water_hit_rings.gdshaderinc"
#include "res://art/shaders/water_glitter.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D caustic_pattern : filter_linear_mipmap, repeat_enable;
uniform sampler2D band_ramp : source_color, filter_linear;

group_uniforms body;
// Absorção por metro de água em cada canal: o vermelho some primeiro.
uniform vec3 absorption = vec3(0.55, 0.16, 0.08);
uniform float band_density : hint_range(0.05, 4.0) = 0.9;
uniform float band_count : hint_range(2.0, 6.0) = 4.0;
uniform float deep_opacity : hint_range(0.0, 1.0) = 0.92;
uniform float band_brightness : hint_range(0.2, 3.0) = 1.25;
uniform vec3 shallow_tint : source_color = vec3(0.86, 1.0, 0.94);
uniform float refraction_strength : hint_range(0.0, 0.3) = 0.07;
uniform float refraction_depth : hint_range(0.1, 4.0) = 1.2;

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

group_uniforms caustics;
uniform float caustics_strength : hint_range(0.0, 3.0) = 1.1;
uniform float caustics_scale = 0.42;
uniform float caustics_depth : hint_range(0.2, 6.0) = 2.4;
uniform vec3 caustics_color : source_color = vec3(1.0, 0.97, 0.82);
uniform float sunlight : hint_range(0.0, 1.0) = 1.0;

group_uniforms reflection;
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.85;
uniform float reflection_distance : hint_range(2.0, 80.0) = 28.0;
uniform float reflection_thickness : hint_range(0.1, 6.0) = 1.6;
uniform float reflection_blur : hint_range(0.0, 6.0) = 2.2;
uniform float reflection_max_view : hint_range(10.0, 400.0) = 140.0;
// Em metros à câmera: o fundo passa gradualmente ao perfil usado pelo LOD barato.
uniform vec2 water_lod_blend = vec2(110.0, 145.0);

group_uniforms craters;
// Crateras do mundo gerado (WildsCraterWater): x, z e raio; a água some dentro delas.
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

float view_z_of(float depth, mat4 inverse_projection, vec2 screen_uv) {
	vec4 view = inverse_projection * vec4(screen_uv * 2.0 - 1.0, depth, 1.0);

	return view.z / view.w;
}

vec3 world_of(float depth, mat4 inverse_projection, mat4 inverse_view, vec2 screen_uv) {
	vec4 view = inverse_projection * vec4(screen_uv * 2.0 - 1.0, depth, 1.0);

	return (inverse_view * vec4(view.xyz / view.w, 1.0)).xyz;
}

bool is_inside_crater(vec2 position) {
	for (int index = 0; index < min(crater_count, MAX_CRATERS); index++) {
		if (distance(position, crater_circles[index].xy) < crater_circles[index].z) {
			return true;
		}
	}

	return false;
}

// Mapa de fluxo de duas fases: cada camada anda com a água e some antes de voltar ao começo.
vec2 flow_velocity(vec4 data) {
	vec2 direction = data.rg * 2.0 - 1.0;
	float speed = data.b * flow_max_speed;

	return mix(ambient_drift, direction * speed, smoothstep(0.0, 0.06, data.b));
}

vec4 flow_sample(sampler2D pattern, vec2 position, float scale, vec2 velocity) {
	float cycle = flow_cycle_seconds;
	float phase_a = fract(TIME / cycle);
	float phase_b = fract(TIME / cycle + 0.5);
	float weight_a = 1.0 - abs(1.0 - 2.0 * phase_a);
	vec2 uv_a = position * scale - velocity * scale * phase_a * cycle;
	vec2 uv_b = position * scale - velocity * scale * phase_b * cycle + vec2(0.37, 0.61);

	return texture(pattern, uv_a) * weight_a + texture(pattern, uv_b) * (1.0 - weight_a);
}

// Reflexo do mundo: marcha o raio refletido na profundidade da tela. xyz = cor, w = quanto vale.
vec4 screen_reflection(vec3 view_position, vec3 view_normal, mat4 projection, mat4 inverse_projection, vec2 pixel) {
	vec3 ray = reflect(normalize(view_position), view_normal);
	float jitter = fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453);
	float step_length = reflection_distance / float(REFLECTION_STEPS);

	if (ray.z > 0.0) {
		return vec4(0.0);
	}

	for (int index = 1; index <= REFLECTION_STEPS; index++) {
		vec3 point = view_position + ray * step_length * (float(index) + jitter);
		vec4 clip = projection * vec4(point, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;

		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			return vec4(0.0);
		}

		float scene_z = view_z_of(texture(depth_texture, uv).r, inverse_projection, uv);
		float behind = scene_z - point.z;

		if (behind > 0.0 && behind < max(reflection_thickness, step_length * 1.3)) {
			vec2 edge = smoothstep(vec2(0.0), vec2(0.12), min(uv, 1.0 - uv));
			float range = 1.0 - float(index) / float(REFLECTION_STEPS);

			return vec4(textureLod(screen_texture, uv, reflection_blur).rgb, edge.x * edge.y * range);
		}
	}

	return vec4(0.0);
}

void fragment() {
	bool is_crater_water = flow_data.a > 0.5;

	if (is_crater_water && is_inside_crater(world_position.xz)) {
		discard;
	}

	float view_distance = -VERTEX.z;
	float near_detail = 1.0 - smoothstep(reflection_max_view * 0.6, reflection_max_view, view_distance);
	vec2 velocity = flow_velocity(flow_data);
	float speed_share = flow_data.b;

	// Superfície: dois ruídos andando com a água e os anéis das batidas.
	vec2 ripple_a = flow_sample(ripple_normal_a, world_position.xz, ripple_scale, velocity).xy * 2.0 - 1.0;
	vec2 ripple_b = texture(ripple_normal_b, world_position.xz * ripple_scale * 1.7 + TIME * vec2(-0.025, 0.035)).xy * 2.0 - 1.0;
	vec3 rings = ring_waves(world_position.xz);
	// Ao longe a ondinha se repetiria em escamas: a água alisa e espelha o céu.
	float calm = 1.0 - 0.7 * smoothstep(12.0, 90.0, view_distance);
	vec2 slope = (ripple_a + ripple_b * 0.5) * ripple_strength * 1.4 * calm + rings.xy;
	vec3 world_normal = normalize(vec3(-slope.x, 1.0, -slope.y));

	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);

	// Fundo visto através da água (refração; sem refratar o que está na frente da água).
	float depth_here = texture(depth_texture, SCREEN_UV).r;
	vec3 floor_here = world_of(depth_here, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, SCREEN_UV);
	float column_here = max(world_position.y - floor_here.y, 0.0);
	vec2 bent_uv = SCREEN_UV + slope * refraction_strength * clamp(column_here / refraction_depth, 0.0, 1.0);
	float depth_bent = texture(depth_texture, bent_uv).r;
	float view_z_bent = view_z_of(depth_bent, INV_PROJECTION_MATRIX, bent_uv);
	bool is_in_front = view_z_bent > VERTEX.z;
	vec2 look_uv = is_in_front ? SCREEN_UV : bent_uv;
	float look_depth = is_in_front ? depth_here : depth_bent;
	vec3 floor_world = world_of(look_depth, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, look_uv);
	float column = max(world_position.y - floor_world.y, 0.0);
	float ray_length = min(distance(floor_world, world_position), MAX_RAY_LENGTH);
	// Céu ao fundo (profundidade zero): conta como água funda.
	ray_length = look_depth <= 0.0001 ? MAX_RAY_LENGTH : ray_length;
	column = look_depth <= 0.0001 ? 99.0 : column;

	// O mesmo perfil do LOD barato entra antes do corte de distância; perto a profundidade continua
	// sendo a real. Malhas especiais sem UV2 continuam a usar o fundo lido na tela.
	float profile_blend = smoothstep(water_lod_blend.x, water_lod_blend.y, view_distance)
			* step(0.001, water_profile.y);
	float lod_column = profiled_column(water_profile, water_floor_depth, column);
	column = mix(column, lod_column, profile_blend);
	column_here = mix(column_here, lod_column, profile_blend);
	ray_length = mix(ray_length, lod_column, profile_blend);

	vec3 floor_color = textureLod(screen_texture, look_uv, 0.0).rgb;
	vec3 transmittance = exp(-absorption * ray_length);

	// Cáusticas no fundo próximo; não busca as duas texturas onde já desapareceram.
	float caustic_gate = (1.0 - smoothstep(0.0, caustics_depth, column)) * smoothstep(0.0, 0.1, column);
	float caustic_weight = caustic_gate * sunlight * near_detail * caustics_strength;

	if (caustic_weight > 0.005) {
		vec2 caustic_uv = floor_world.xz * caustics_scale;
		float caustic_a = texture(caustic_pattern, caustic_uv + vec2(TIME * 0.03, TIME * 0.02)).r;
		float caustic_b = texture(caustic_pattern, caustic_uv * 1.3 - vec2(TIME * 0.025, -TIME * 0.035)).g;
		float caustic_net = pow(min(caustic_a, caustic_b) * 1.8 + max(caustic_a, caustic_b) * 0.35, 1.5);

		floor_color += caustics_color * caustic_net * caustic_weight;
	}

	floor_color = mix(floor_color, far_floor_color * max(sunlight, 0.25), profile_blend);

	// Cor: absorção por canal cortada em faixas chapadas (a mesma espessura escolhe a faixa).
	float body = 1.0 - exp(-band_density * min(column, 12.0));
	float bands = max(band_count, 2.0);
	float band_index = min(floor(body * bands), bands - 1.0);
	float body_share = band_index / (bands - 1.0) * deep_opacity;
	vec3 band_color = texture(band_ramp, vec2((band_index + 0.5) / bands, 0.5)).rgb;

	// Rio e lagoa: cor corrida, sem degrau, e o fundo à vista.
	float sheltered = sheltered_share(flow_data.a);

	if (sheltered > 0.5) {
		band_color = sheltered_color(foam_noise, world_position.xz, body);
		body_share = body * 0.8;
	}

	band_color = water_mood(band_color, sunlight);

	vec3 seen_floor = floor_color * transmittance * shallow_tint;

	// Espuma: margem, o que fura a água, corredeira e anel de batida.
	vec2 foam_position = world_position.xz;
	vec4 foam_sample = flow_sample(foam_noise, foam_position, foam_scale, velocity);
	float shore_level = shore_foam_level(column_here, foam_sample.g, shore_foam_width, shore_foam_amount, sheltered);
	float rapids_level = smoothstep(rapids_start, 1.0, speed_share) * rapids_amount;
	// Corredeira: espuma em fios compridos correndo rio abaixo, não manchas redondas.
	float rapids_streaks = rapids_level > 0.01 ? streak_foam(foam_noise, world_position.xz, velocity, foam_scale) : 0.0;
	float ring_level = smoothstep(0.25, 0.9, rings.z) * 0.72;
	float foam_level = max(shore_level, ring_level);
	float foam_core = max(foam_cut(foam_sample.r, foam_level), foam_cut(rapids_streaks, rapids_level * 0.55));
	float distance_to_eye = distance(CAMERA_POSITION_WORLD, world_position);

	// Rio/lagoa não têm cristas do lago aberto: não pagam as cinco amostras desse desenho.
	if (sheltered < 0.5) {
		float crests = wave_crests(ripple_normal_a, world_position, distance_to_eye,
				1.0 - smoothstep(0.4, 2.2, column_here));

		foam_core = max(foam_core, 0.85 * mix(0.45, 1.0, sunlight) * crests);
	}

	float foam_halo = foam_cut(foam_sample.r, foam_level + foam_outline) * (1.0 - foam_core);

	vec3 water_color = mix(seen_floor, vec3(0.0), body_share);

	EMISSION = water_color;
	ALBEDO = band_color * band_brightness * body_share;

	// Reflexo do mundo (perto) misturado por Fresnel; o céu vem do reflexo do motor.
	float fresnel = 0.04 + 0.96 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec4 mirrored = vec4(0.0);

	// Olhando de cima o Fresnel deixa o reflexo abaixo de 1%: a marcha (a parte cara) não roda.
	float mirror_weight = fresnel * reflection_strength * near_detail;

	if (view_distance < reflection_max_view && mirror_weight > MIN_MIRROR_WEIGHT) {
		mirrored = screen_reflection(VERTEX, NORMAL, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, FRAGCOORD.xy);
	}

	float mirror_share = mirrored.a * mirror_weight;

	EMISSION = mix(EMISSION, mirrored.rgb, mirror_share);
	// Espuma é coisa iluminada (albedo), não luz própria: de noite apaga junto com o resto.
	EMISSION *= 1.0 - max(foam_core, foam_halo * 0.7);
	ALBEDO = mix(ALBEDO, foam_edge_color, foam_halo * 0.7);
	ALBEDO = mix(ALBEDO, foam_color, foam_core);

	vec3 to_eye = CAMERA_POSITION_WORLD - world_position;
	float shore_fade = smoothstep(0.0, 0.18, column_here);
	float foam_matte = 1.0 - foam_core;

	EMISSION += sun_glitter(ripple_normal_a, world_position, to_eye / distance_to_eye, distance_to_eye, sunlight)
			* foam_matte * shore_fade;
	ALPHA = 1.0;
	ROUGHNESS = roughness_base + foam_core * 0.8;
	SPECULAR = 0.6 * dusk_mirror(sunlight) * (1.0 - 0.75 * storm_amount) * (1.0 - mirror_share) * shore_fade * foam_matte;
}
