shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Tufos de grama: cada instância é um tufo de folhas finas. Dois usos:
// - GrassCover sobre o BlastGround (ground_from_textures): a altura do chão (cratera) e a máscara
//   de queimado vêm das mesmas texturas do BlastGround, então a grama afunda com a cratera, seca e
//   some onde o chão queima e volta quando ele sara;
// - WildsGrass no mundo gerado: a altura já vem na posição da instância e o ladrilho leva a cor do
//   bioma nos quatro cantos (tint_*), misturada pela posição do tufo dentro dele. Ladrilho sobre um
//   chão de cratera (WildsScar, ground_by_position): o estrago (afundado da cratera e queimado) sai
//   das texturas daquele BlastGround, achadas pela posição do tufo no quadrado ground_rect.
// INSTANCE_CUSTOM = (u, v da amostra do chão, sorteio 0..1, flor: 0 nenhuma, k/4 a cor k de 1 a 4).
// COLOR.r = 1 marca a flor no topo do tufo (some nos tufos sem flor) e COLOR.g = 1 o miolo dela.
// Corte (WildsGrass.cut_along): o tufo cuja raiz cai numa faixa de cut_lines vira toco baixo.

uniform sampler2D height_texture : repeat_disable, filter_linear;
uniform sampler2D mask_texture : repeat_disable, filter_linear;
uniform vec3 root_color : source_color = vec3(0.09, 0.3, 0.07);
uniform vec3 tip_color : source_color = vec3(0.42, 0.78, 0.16);
uniform vec3 sun_tip_color : source_color = vec3(0.82, 0.92, 0.28);
uniform vec3 dry_color : source_color = vec3(0.72, 0.6, 0.26);
// Flores 1 a 4: margarida, centáurea azul, violeta e papoula vermelha.
uniform vec3 flower_color_a : source_color = vec3(1.0, 0.97, 0.88);
uniform vec3 flower_color_b : source_color = vec3(0.13, 0.24, 0.9);
uniform vec3 flower_color_c : source_color = vec3(0.52, 0.3, 0.9);
uniform vec3 flower_color_d : source_color = vec3(0.96, 0.14, 0.09);
uniform vec3 flower_center_color : source_color = vec3(1.0, 0.78, 0.2);
uniform vec3 poppy_center_color : source_color = vec3(0.08, 0.04, 0.04);
uniform float poppy_head_scale = 1.32;
// Vento: direção no chão, metros por segundo das rajadas e quanto a ponta deita.
uniform vec2 wind_direction = vec2(0.8, 0.6);
uniform float wind_speed = 1.6;
uniform float wind_bend = 0.22;
// Metros em que o tufo começa a encolher e em que já sumiu (o gramado do chão segue por baixo).
uniform float fade_from = 45.0;
uniform float fade_to = 65.0;
uniform bool ground_from_textures = true;
uniform bool ground_by_position = false;
// Quadrado do chão de cratera no mundo: x e z mínimos e o lado.
uniform vec3 ground_rect = vec3(0.0, 0.0, 1.0);
// Altura do miolo da flor no tufo (GrassCover: BLADE_HEIGHT * 1.02) e o quanto a cabeça cresce: ela
// gira para a câmera (um disco deitado visto de lado vira um risco).
uniform float head_height = 0.51;
uniform float head_scale = 0.95;
// Lado do ladrilho do WildsGrass (o nó fica no canto de menor x e z) e a cor do bioma nos cantos,
// já dividida pela relva de referência (1 = sem mudança).
uniform float tile_size = 16.0;
// Faixas cortadas pela lâmina: (x, z do começo, x, z do fim) e meia largura de cada uma.
const int MAX_CUTS = 16;
const float CUT_STUBBLE = 0.18;
const float CUT_EDGE = 0.35;
uniform vec4 cut_lines[MAX_CUTS];
uniform float cut_half_widths[MAX_CUTS];
uniform int cut_count = 0;
instance uniform vec3 tint_low_x_low_z = vec3(1.0);
instance uniform vec3 tint_high_x_low_z = vec3(1.0);
instance uniform vec3 tint_low_x_high_z = vec3(1.0);
instance uniform vec3 tint_high_x_high_z = vec3(1.0);

varying float tip;
varying float dryness;
varying float tint;
varying float flower_kind;
varying float is_head;
varying float is_center;
varying vec3 tile_tint;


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


// 1 dentro de alguma faixa cortada, 0 fora (borda macia de CUT_EDGE).
float cut_share(vec2 point) {
	float share = 0.0;

	for (int index = 0; index < min(cut_count, MAX_CUTS); index++) {
		vec2 start = cut_lines[index].xy;
		vec2 line = cut_lines[index].zw - start;
		float along = clamp(dot(point - start, line) / max(dot(line, line), 0.0001), 0.0, 1.0);
		float distance_to_line = length(point - start - line * along);

		share = max(share, 1.0 - smoothstep(
			cut_half_widths[index] - CUT_EDGE, cut_half_widths[index], distance_to_line
		));
	}

	return share;
}


void vertex() {
	vec2 ground_uv = INSTANCE_CUSTOM.xy;
	float draw = INSTANCE_CUSTOM.z;
	vec3 root_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 in_ground = (root_world.xz - ground_rect.xy) / ground_rect.z;
	float samples = float(textureSize(height_texture, 0).x);
	bool is_on_ground = ground_by_position && all(greaterThanEqual(in_ground, vec2(0.0)))
		&& all(lessThanEqual(in_ground, vec2(1.0)));
	vec2 sample_uv = is_on_ground ? (in_ground * (samples - 1.0) + 0.5) / samples : ground_uv;
	bool reads_ground = ground_from_textures || is_on_ground;
	float burn = reads_ground ? textureLod(mask_texture, sample_uv, 0.0).r : 0.0;
	float ground_height = reads_ground ? textureLod(height_texture, sample_uv, 0.0).r : 0.0;
	vec2 in_tile = clamp((root_world.xz - NODE_POSITION_WORLD.xz) / tile_size, 0.0, 1.0);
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
	// A cabeça da flor encara a câmera (a instância só tem posição e escala uniforme).
	vec3 head_center = vec3(0.0, head_height, 0.0);
	vec3 camera_local = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) / length(MODEL_MATRIX[0].xyz);
	vec3 to_camera = normalize(camera_local - head_center);
	vec3 head_right = normalize(cross(vec3(0.0, 1.0, 0.0), to_camera));
	vec3 head_up = cross(to_camera, head_right);
	float is_poppy = step(3.5, round(INSTANCE_CUSTOM.w * 4.0));
	vec3 petal = (VERTEX - head_center) * head_scale * mix(1.0, poppy_head_scale, is_poppy);
	vec3 facing = head_center + head_right * petal.x + head_up * petal.z + to_camera * petal.y;

	is_center = COLOR.g;
	flower_kind = INSTANCE_CUSTOM.w;
	dryness = smoothstep(0.02, 0.16, burn);
	tint = hash(root_world.xz * 0.917);
	tile_tint = mix(
		mix(tint_low_x_low_z, tint_high_x_low_z, in_tile.x),
		mix(tint_low_x_high_z, tint_high_x_high_z, in_tile.x),
		in_tile.y
	);
	VERTEX.xz = spin * VERTEX.xz;
	VERTEX = mix(VERTEX, facing, is_head);
	// Tufo sem flor: a cabeça encolhe até sumir dentro da ponta.
	VERTEX *= shown * (0.65 + draw * 0.6);
	VERTEX = mix(VERTEX, VERTEX * step(0.01, flower_kind), is_head);
	VERTEX.xz += bend * tip * tip * shown;
	// Tufo cortado: só o toco fica, sem flor.
	float cut = cut_share(root_world.xz);
	VERTEX.y *= mix(1.0, CUT_STUBBLE, cut);
	VERTEX *= mix(1.0, 1.0 - cut, is_head);
	VERTEX.y += ground_height;
	// Luz de gramado: a folha acende como o chão, não pelo lado fino dela.
	NORMAL = vec3(0.0, 1.0, 0.0);
}


void fragment() {
	vec3 blade = mix(root_color, mix(tip_color, sun_tip_color, tint * 0.6), smoothstep(0.0, 1.0, tip));
	float kind = round(flower_kind * 4.0);
	vec3 flower = kind < 1.5 ? flower_color_a : (kind < 2.5 ? flower_color_b : (kind < 3.5 ? flower_color_c : flower_color_d));

	// Miolo amarelo na margarida, miolo escuro na papoula e tom mais fundo nas demais.
	vec3 center_tint = kind < 1.5
		? flower_center_color
		: (kind > 3.5 ? poppy_center_color : flower * 0.45);

	flower = mix(flower, center_tint, is_center);
	blade *= tile_tint;
	blade = mix(blade, dry_color * (0.7 + tip * 0.5), dryness);
	ALBEDO = mix(blade, flower, is_head);
	BACKLIGHT = vec3(0.25, 0.35, 0.12) * tip * (1.0 - is_head);
	ROUGHNESS = 0.85;
	AO = mix(0.55, 1.0, tip);
	AO_LIGHT_AFFECT = 0.6;
}
