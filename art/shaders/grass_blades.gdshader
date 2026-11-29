shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Tufos de grama de um GrassCover sobre o BlastGround: cada instância é um tufo de folhas finas.
// A altura do chão (cratera) e a máscara de queimado vêm das mesmas texturas do BlastGround, então
// a grama afunda com a cratera, seca e some onde o chão queima e volta quando ele sara.
// INSTANCE_CUSTOM = (u, v da amostra do chão, sorteio 0..1, flor 0/1). COLOR.r = 1 marca a
// flor no topo do tufo (some nos tufos sem flor) e COLOR.g = 1 o miolo amarelo dela.

uniform sampler2D height_texture : repeat_disable, filter_linear;
uniform sampler2D mask_texture : repeat_disable, filter_linear;
// Relevo fixo por baixo do chão (GroundRelief) numa grade grossa; preto = plano. sample_count é o
// lado das texturas de cratera, base_sample_count o da grade do relevo.
uniform sampler2D base_height_texture : repeat_disable, filter_linear, hint_default_black;
uniform float sample_count = 193.0;
uniform float base_sample_count = 2.0;
// Tom multiplicado nas folhas (a relva do bioma em volta).
uniform vec3 blade_tint : source_color = vec3(1.0);
uniform vec3 root_color : source_color = vec3(0.13, 0.33, 0.16);
uniform vec3 tip_color : source_color = vec3(0.56, 0.8, 0.36);
uniform vec3 sun_tip_color : source_color = vec3(0.86, 0.9, 0.45);
uniform vec3 dry_color : source_color = vec3(0.72, 0.6, 0.26);
uniform vec3 flower_color_a : source_color = vec3(0.98, 0.62, 0.78);
uniform vec3 flower_color_b : source_color = vec3(1.0, 0.95, 0.82);
uniform vec3 flower_color_c : source_color = vec3(0.7, 0.62, 1.0);
uniform vec3 flower_center_color : source_color = vec3(1.0, 0.78, 0.2);
// Vento: direção no chão, metros por segundo das rajadas e quanto a ponta deita.
uniform vec2 wind_direction = vec2(0.8, 0.6);
uniform float wind_speed = 1.6;
uniform float wind_bend = 0.22;
// Metros em que o tufo começa a encolher e em que já sumiu (o gramado do chão segue por baixo).
uniform float fade_from = 45.0;
uniform float fade_to = 65.0;

varying float tip;
varying float dryness;
varying float tint;
varying float flower_kind;
varying float is_head;
varying float is_center;


float hash(vec2 point) {
	return fract(sin(dot(point, vec2(12.9898, 78.233))) * 43758.5453);
}


float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	vec2 smooth_local = local * local * (3.0 - 2.0 * local);
	float bottom = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), smooth_local.x);
	float top = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), smooth_local.x);

	return mix(bottom, top, smooth_local.y);
}


void vertex() {
	vec2 ground_uv = INSTANCE_CUSTOM.xy;
	float draw = INSTANCE_CUSTOM.z;
	float burn = textureLod(mask_texture, ground_uv, 0.0).r;
	vec2 square_uv = (ground_uv * sample_count - 0.5) / (sample_count - 1.0);
	vec2 base_uv = square_uv * (base_sample_count - 1.0) / base_sample_count + 0.5 / base_sample_count;
	float ground_height = textureLod(height_texture, ground_uv, 0.0).r
		+ textureLod(base_height_texture, base_uv, 0.0).r;
	vec3 root_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float camera_distance = length(root_world - CAMERA_POSITION_WORLD);
	float alive = 1.0 - smoothstep(0.12, 0.3, burn);
	float shown = alive * (1.0 - smoothstep(fade_from, fade_to, camera_distance));
	float angle = draw * TAU;
	mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	float gust = value_noise(root_world.xz * 0.12 - wind_direction * TIME * wind_speed * 0.12);
	float flutter = sin(TIME * 2.3 + draw * 17.0 + root_world.x * 0.7) * 0.25;
	vec2 bend = normalize(wind_direction) * (gust * 1.2 + flutter) * wind_bend;

	tip = UV.y;
	is_head = COLOR.r;
	is_center = COLOR.g;
	flower_kind = INSTANCE_CUSTOM.w;
	dryness = smoothstep(0.02, 0.16, burn);
	tint = hash(ground_uv * 917.0);
	VERTEX.xz = spin * VERTEX.xz;
	// Tufo sem flor: a cabeça encolhe até sumir dentro da ponta.
	VERTEX *= shown * (0.65 + draw * 0.6);
	VERTEX = mix(VERTEX, VERTEX * flower_kind, is_head);
	VERTEX.xz += bend * tip * tip * shown;
	VERTEX.y += ground_height;
	// Luz de gramado: a folha acende como o chão, não pelo lado fino dela.
	NORMAL = vec3(0.0, 1.0, 0.0);
}


void fragment() {
	vec3 blade = mix(root_color, mix(tip_color, sun_tip_color, tint * 0.6), smoothstep(0.0, 1.0, tip));

	blade *= blade_tint;
	vec3 flower = mix(mix(flower_color_a, flower_color_b, step(0.4, tint)), flower_color_c, step(0.8, tint));

	flower = mix(flower, flower_center_color, is_center);
	blade = mix(blade, dry_color * (0.7 + tip * 0.5), dryness);
	ALBEDO = mix(blade, flower, is_head);
	BACKLIGHT = vec3(0.25, 0.35, 0.12) * tip * (1.0 - is_head);
	ROUGHNESS = 0.85;
	AO = mix(0.55, 1.0, tip);
	AO_LIGHT_AFFECT = 0.6;
}
