shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Tufos de grama e flores silvestres: cada instância é um tufo de folhas finas com caule e flor.
// Dois usos:
// - GrassCover sobre o BlastGround (ground_from_textures = true, detailed_flowers = false): a altura
//   do chão (cratera) e a máscara de queimado vêm das texturas do BlastGround em INSTANCE_CUSTOM.xy,
//   então a grama afunda com a cratera, seca e some onde o chão queima e volta quando ele sara;
// - WildsGrass no mundo gerado (ground_from_textures = false, detailed_flowers = true): a altura já
//   vem na posição da instância e o ladrilho leva a cor do bioma nos quatro cantos (tint_*).
//   INSTANCE_CUSTOM.x = tamanho da flor (negativo = botão fechado), y = inclinação natural da flor
//   em radianos. Ladrilho sobre um chão de cratera (WildsScar, ground_by_position): o estrago sai
//   das texturas daquele BlastGround, achadas pela posição do tufo no quadrado ground_rect.
// Nos dois: INSTANCE_CUSTOM.z = sorteio 0..1, w = flor (0 nenhuma, k/4 a cor k de 1 a 4).
// COLOR.r = 1 marca a cabeça da flor, COLOR.g = 1 o miolo, COLOR.b = 1 o caule, COLOR.a = lâmina.
// Corte (WildsGrass.cut_along): o tufo cuja raiz cai numa faixa de cut_lines vira toco baixo.

#include "res://art/shaders/blast_wind.gdshaderinc"
#include "res://art/shaders/grass_cuts.gdshaderinc"
#include "res://art/shaders/gloom.gdshaderinc"
#include "res://art/shaders/cloud_shadow.gdshaderinc"

uniform sampler2D height_texture : repeat_disable, filter_linear;
uniform sampler2D mask_texture : repeat_disable, filter_linear;
uniform vec3 root_color : source_color = vec3(0.34, 0.6, 0.2);
uniform vec3 tip_color : source_color = vec3(0.45, 0.73, 0.24);
uniform vec3 sun_tip_color : source_color = vec3(0.6, 0.83, 0.32);
uniform vec3 dry_color : source_color = vec3(0.72, 0.6, 0.26);
// Acabamento de pincel só no capim do mundo aberto. O BlastGround, o trigo,
// o caule e a cabeça da flor mantêm a resposta antiga. A massa de sombra
// diminui antes de a lâmina virar a cor pintada do terreno.
uniform float painted_blade_strength : hint_range(0.0, 1.0) = 0.9;
// Trigo (WheatTufts, INSTANCE_CUSTOM.w = -1 e y = quanto amadureceu): pé, talo e espiga maduros, a
// espiga pálida e o verde da cevada.
uniform vec3 straw_root_color : source_color = vec3(0.42, 0.3, 0.1);
uniform vec3 straw_color : source_color = vec3(0.85, 0.66, 0.26);
uniform vec3 ear_color : source_color = vec3(0.96, 0.7, 0.22);
uniform vec3 pale_ear_color : source_color = vec3(0.98, 0.85, 0.5);
uniform vec3 green_crop_color : source_color = vec3(0.5, 0.62, 0.18);
const float WHEAT_BEND = 1.7;
// Flores 1 a 4: margarida, centáurea azul, violeta e papoula vermelha.
// A flor branca é a grande: aberta por cima da relva, vê-se de longe.
uniform float white_head_scale : hint_range(0.5, 3.0) = 1.7;
uniform vec3 flower_color_a : source_color = vec3(1.0, 0.97, 0.88);
uniform vec3 flower_color_b : source_color = vec3(0.3, 0.42, 0.96);
uniform vec3 flower_color_c : source_color = vec3(0.52, 0.3, 0.9);
uniform vec3 flower_color_d : source_color = vec3(0.97, 0.3, 0.2);
uniform vec3 flower_center_color : source_color = vec3(1.0, 0.78, 0.2);
uniform vec3 poppy_center_color : source_color = vec3(0.08, 0.04, 0.04);
uniform float poppy_head_scale = 1.28;
// Vento: direção no chão, metros por segundo das rajadas e quanto a ponta deita.
uniform vec2 wind_direction = vec2(0.8, 0.6);
uniform float wind_speed = 1.6;
uniform float wind_bend = 0.22;
// Metros em que o tufo começa a encolher e em que já sumiu (o gramado do chão segue por baixo).
uniform float fade_from = 45.0;
uniform float fade_to = 65.0;
uniform bool ground_from_textures = true;
uniform bool ground_by_position = false;
uniform bool detailed_flowers = false;
// Quadrado do chão de cratera no mundo: x e z mínimos e o lado.
uniform vec3 ground_rect = vec3(0.0, 0.0, 1.0);
// Altura do miolo da flor no tufo e escala geral da cabeça.
uniform float head_height = 0.51;
uniform float head_scale = 0.95;
// Lado do ladrilho do WildsGrass e a cor do bioma nos quatro cantos (já dividida pela referência).
uniform float tile_size = 16.0;
// Quem anda no capim (GrassPusher): xyz = pés, w = raio. As lâminas dentro do raio deitam para
// fora e abaixam, só com os pés até PUSH_HEIGHT acima do chão.
global uniform vec4 grass_pusher;
const float PUSH_BEND = 0.55;
const float PUSH_FLATTEN = 0.45;
const float PUSH_HEIGHT = 1.2;
// Linha de visão (PlayerCamera): xyz = peito do jogador e centro do alvo travado, w = 1 ligado.
// O tufo perto do raio da câmera até eles, ou colado na lente, encolhe: senão o capim alto tapava
// o lobo travado e entrava na frente da câmera (revisão de 13/12). Só até SIGHT_RANGE da câmera;
// o raio termina SIGHT_END_ROOM antes do ponto (o capim nos pés deles fica). Números do Claude.
global uniform vec4 grass_sight_body;
global uniform vec4 grass_sight_target;
const float SIGHT_RANGE = 14.0;
const float SIGHT_RADIUS = 0.55;
const float SIGHT_END_ROOM = 0.45;
const float SIGHT_LENS_ROOM = 1.3;
// Vento de explosão cheio: quanto a ponta vai para o lado e quanto abaixa.
const float BLAST_BEND = 0.8;
const float BLAST_FLATTEN = 0.5;
// Faixas cortadas (grass_cuts.gdshaderinc): o toco que fica e a cor do queimado na beira.
const float CUT_STUBBLE = 0.18;
const vec3 CHAR_COLOR = vec3(0.035, 0.028, 0.022);
instance uniform vec3 tint_low_x_low_z = vec3(1.0);
instance uniform vec3 tint_high_x_low_z = vec3(1.0);
instance uniform vec3 tint_low_x_high_z = vec3(1.0);
instance uniform vec3 tint_high_x_high_z = vec3(1.0);
// Máscara de 32 bits em dois inteiros de 16 bits dos cortes que tocam este ladrilho (WildsGrass).
instance uniform ivec2 cut_mask = ivec2(65535, 65535);

varying float tip;
varying float blade_u;
varying float blade_id;
varying float dryness;
varying float tint;
varying float flower_kind;
varying float is_head;
varying float is_center;
varying float is_stem;
varying float bud_flag;
varying float cam_distance;
varying vec2 head_disc;
varying vec3 tile_tint;
varying flat vec3 under_cloud;
varying float burn_share;
// Trigo: quanto amadureceu (-1 em tudo que não é trigo) e a onda do vento que passa agora.
varying float ripeness;
varying float wave;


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


// Contorno radial das pétalas em torno do centro (0..1): 5 para papoula/margarida/violeta,
// 10 pontas estreladas para centáurea e contorno fechado para botão.
float petal_profile(float theta, float kind, float is_bud) {
	float lobe_five = 0.5 + 0.5 * cos(theta * 5.0);
	float lobe_ten = 0.5 + 0.5 * cos(theta * 10.0);
	float daisy = 0.44 + 0.56 * pow(lobe_five, 0.72);
	float cornflower = 0.46 + 0.54 * lobe_ten;
	float violet = 0.56 + 0.44 * pow(lobe_five, 0.8);
	float poppy = 0.68 + 0.32 * pow(lobe_five, 0.55);
	float open_shape = kind < 1.5 ? daisy : (kind < 2.5 ? cornflower : (kind < 3.5 ? violet : poppy));

	return mix(open_shape, 0.52, is_bud);
}


// Quanto a lâmina deita para fora de quem pisa ali perto (deslocamento no espaço do tufo).
vec3 pushed_aside(vec3 root_world, float ground_height, float blade_tip) {
	if (grass_pusher.w <= 0.0) {
		return vec3(0.0);
	}

	vec2 away = root_world.xz - grass_pusher.xz;
	float dist_sq = dot(away, away);

	if (dist_sq >= grass_pusher.w * grass_pusher.w) {
		return vec3(0.0);
	}

	float distance_to_feet = sqrt(dist_sq);
	float feet_above = grass_pusher.y - root_world.y - ground_height;
	float push = (1.0 - smoothstep(grass_pusher.w * 0.35, grass_pusher.w, distance_to_feet))
			* (1.0 - smoothstep(PUSH_HEIGHT * 0.5, PUSH_HEIGHT, abs(feet_above)));
	vec2 outward = away / max(distance_to_feet, 0.001);

	return vec3(outward.x * PUSH_BEND, -PUSH_FLATTEN * blade_tip, outward.y * PUSH_BEND)
			* push * blade_tip;
}


// 0 colado no raio da câmera até sight.xyz, 1 longe dele (sight.w = 0: desligado).
float off_sight_line(vec3 point, vec4 sight, vec3 eye) {
	if (sight.w <= 0.0) {
		return 1.0;
	}

	vec3 line = sight.xyz - eye;
	float length_sq = max(dot(line, line), 0.0001);
	float end = max(1.0 - SIGHT_END_ROOM / sqrt(length_sq), 0.0);
	float along = clamp(dot(point - eye, line) / length_sq, 0.0, end);
	float away = distance(point, eye + line * along);

	return smoothstep(SIGHT_RADIUS * 0.4, SIGHT_RADIUS, away);
}


// Quanto do tufo fica, pela linha de visão até o jogador e o alvo e pela lente.
// (eye: the camera; the stage built-ins do not reach plain functions.)
float sight_share(vec3 root_world, float camera_distance, vec3 eye) {
	if (camera_distance > SIGHT_RANGE) {
		return 1.0;
	}

	vec3 middle = root_world + vec3(0.0, 0.35, 0.0);

	return off_sight_line(middle, grass_sight_body, eye) * off_sight_line(middle, grass_sight_target, eye)
			* smoothstep(SIGHT_LENS_ROOM * 0.5, SIGHT_LENS_ROOM, distance(middle, eye));
}


void vertex() {
	vec2 ground_uv = INSTANCE_CUSTOM.xy;
	float draw = INSTANCE_CUSTOM.z;
	vec3 root_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 in_ground = (root_world.xz - ground_rect.xy) / ground_rect.z;
	bool is_on_ground = ground_by_position && all(greaterThanEqual(in_ground, vec2(0.0)))
		&& all(lessThanEqual(in_ground, vec2(1.0)));
	vec2 sample_uv = ground_uv;

	if (is_on_ground) {
		float samples = float(textureSize(height_texture, 0).x);
		sample_uv = (in_ground * (samples - 1.0) + 0.5) / samples;
	}

	bool reads_ground = ground_from_textures || is_on_ground;
	float burn = reads_ground ? textureLod(mask_texture, sample_uv, 0.0).r : 0.0;
	float camera_distance = length(root_world - CAMERA_POSITION_WORLD);
	float alive = 1.0 - smoothstep(0.12, 0.3, burn);
	float shown = alive * (1.0 - smoothstep(fade_from, fade_to, camera_distance))
			* sight_share(root_world, camera_distance, CAMERA_POSITION_WORLD);

	tip = COLOR.r > 0.5 ? 1.0 : UV.y;
	blade_u = UV.x;
	blade_id = COLOR.a;
	is_head = COLOR.r;
	is_center = COLOR.g;
	is_stem = COLOR.b;
	bud_flag = 0.0;
	cam_distance = camera_distance;
	head_disc = vec2(0.0);
	flower_kind = INSTANCE_CUSTOM.w;
	dryness = smoothstep(0.02, 0.16, burn);
	tint = 0.0;
	tile_tint = vec3(1.0);
	under_cloud = cloud_shade(root_world.xz);
	ripeness = INSTANCE_CUSTOM.w < -0.5 ? INSTANCE_CUSTOM.y : -1.0;
	wave = 0.0;

	bool is_flower_part = COLOR.r > 0.5 || COLOR.b > 0.5;

	// Tufo fora do alcance, queimado ou parte de flor num tufo sem flor encolhe a zero sem a conta
	// toda (vertex() não aceita return).
	if (shown <= 0.001 || (is_flower_part && INSTANCE_CUSTOM.w < 0.01)) {
		VERTEX = vec3(0.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
	} else {
		float ground_height = reads_ground ? textureLod(height_texture, sample_uv, 0.0).r : 0.0;
		vec2 in_tile = clamp((root_world.xz - NODE_POSITION_WORLD.xz) / tile_size, 0.0, 1.0);
		float angle = draw * TAU;
		float cos_angle = cos(angle);
		float sin_angle = sin(angle);
		mat2 spin = mat2(vec2(cos_angle, sin_angle), vec2(-sin_angle, cos_angle));
		float gust = value_noise(root_world.xz * 0.12 - wind_direction * TIME * wind_speed * 0.12);
		float flutter = sin(TIME * 2.3 + draw * 17.0 + root_world.x * 0.7) * 0.25;
		vec2 bend = normalize(wind_direction) * (gust * 1.2 + flutter) * wind_bend;

		tint = hash(root_world.xz * 0.917);
		tile_tint = mix(
			mix(tint_low_x_low_z, tint_high_x_low_z, in_tile.x),
			mix(tint_low_x_high_z, tint_high_x_high_z, in_tile.x),
			in_tile.y
		);

		if (COLOR.r > 0.5) {
			float kind = round(INSTANCE_CUSTOM.w * 4.0);
			float is_poppy = step(3.5, kind);
			float packed_size = detailed_flowers ? INSTANCE_CUSTOM.x : 1.0;
			float is_bud = detailed_flowers ? step(packed_size, -0.01) : 0.0;
			float variety_scale = detailed_flowers ? max(abs(packed_size), 0.35) : 1.0;
			float flower_tilt = detailed_flowers ? INSTANCE_CUSTOM.y : 0.0;
			vec3 head_center = vec3(0.0, head_height, 0.0);
			vec3 camera_local = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) / length(MODEL_MATRIX[0].xyz);
			vec3 to_camera = normalize(camera_local - head_center);
			// De perto cada flor aponta para sua inclinação natural; de longe vira suavemente para a câmera.
			vec3 natural_dir = normalize(vec3(
				sin(flower_tilt) * cos_angle,
				cos(flower_tilt),
				sin(flower_tilt) * sin_angle
			));
			float billboard_share = detailed_flowers ? smoothstep(6.0, 20.0, camera_distance) * 0.85 : 1.0;
			vec3 head_normal = normalize(mix(natural_dir, to_camera, billboard_share));
			vec3 ref_axis = abs(head_normal.y) > 0.92 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
			vec3 head_right = normalize(cross(ref_axis, head_normal));
			vec3 head_forward = cross(head_normal, head_right);
			vec2 disc = detailed_flowers ? (UV - vec2(0.5)) * 2.0 : vec2(0.0);
			float radial_shape = detailed_flowers
					? petal_profile(atan(disc.y, disc.x), kind, is_bud)
					: 1.0;
			float head_mul = head_scale * mix(1.0, poppy_head_scale, is_poppy) * variety_scale
					* (kind < 1.5 ? white_head_scale : 1.0);
			vec3 raw_petal = VERTEX - head_center;
			vec2 spun_petal = spin * (raw_petal.xz * radial_shape);
			float cup_y = raw_petal.y * mix(1.0, 2.35, is_bud) * mix(0.85, 1.15, radial_shape);
			vec3 petal = vec3(spun_petal.x, cup_y, spun_petal.y) * head_mul;

			bud_flag = is_bud;
			head_disc = disc;
			VERTEX = head_center + head_right * petal.x + head_forward * petal.z + head_normal * petal.y;
			NORMAL = mix(vec3(0.0, 1.0, 0.0), head_normal, 0.45);
		} else if (COLOR.b > 0.5) {
			// Caule fino sempre visível horizontalmente voltado para a câmera.
			vec2 flat_cam = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz).xz;
			float flat_len = max(length(flat_cam), 0.001);
			vec3 stem_right = vec3(flat_cam.y / flat_len, 0.0, -flat_cam.x / flat_len);

			VERTEX = vec3(0.0, VERTEX.y, 0.0) + stem_right * VERTEX.x;
			NORMAL = vec3(0.0, 1.0, 0.0);
		} else {
			VERTEX.xz = spin * VERTEX.xz;
			NORMAL = vec3(0.0, 1.0, 0.0);
		}

		if (ripeness >= 0.0) {
			wave = smoothstep(0.45, 0.85, gust);
			bend *= WHEAT_BEND;
			VERTEX *= shown * (0.9 + draw * 0.2);
		} else {
			// Tapete baixo e denso, com um tufo alto aqui e ali.
			float tall = smoothstep(0.9, 1.0, draw) * (detailed_flowers ? 1.0 : 0.0);

			VERTEX *= shown * (0.65 + draw * 0.45);
			VERTEX.y *= is_flower_part || !detailed_flowers ? 1.0 : mix(0.72, 1.45, tall);
		}

		VERTEX.xz += bend * tip * tip * shown;
		VERTEX += pushed_aside(root_world, ground_height, tip) * shown;

		vec2 blast = blast_push(root_world.xz);

		VERTEX += vec3(blast.x * BLAST_BEND, -length(blast) * BLAST_FLATTEN, blast.y * BLAST_BEND) * tip * tip * shown;

		burn_share = 0.0;

		uint tile_cut_mask = unpack_cut_mask(cut_mask);

		if (cut_count > 0 && tile_cut_mask != 0u) {
			// Tufo cortado: só o toco fica, sem flor. Queimado: some inteiro (fica a terra), e o da
			// beira encolhe e escurece.
			vec2 cut = cut_share_masked(root_world.xz, tile_cut_mask);
			float gone = max(cut.x, cut.y);

			VERTEX.y *= mix(1.0, CUT_STUBBLE, cut.x);
			VERTEX *= mix(1.0, 1.0 - gone, max(is_head, is_stem)) * (1.0 - cut.y);
			burn_share = cut.y;
		}

		// Metros do mundo: a escala do tufo não pode esticar a altura da cratera (ele boiava na borda).
		VERTEX.y += ground_height / length(MODEL_MATRIX[1].xyz);
	}
}


void fragment() {
	// Mesma faixa de transição do far_grass para o novo acabamento de raiz.
	float paint = detailed_flowers && ripeness < 0.0 && max(is_head, is_stem) < 0.5
			? painted_blade_strength * (1.0 - smoothstep(18.0, 44.0, cam_distance)) : 0.0;
	if (is_head > 0.5) {
		float kind = round(flower_kind * 4.0);
		vec3 flower = kind < 1.5 ? flower_color_a : (kind < 2.5 ? flower_color_b : (kind < 3.5 ? flower_color_c : flower_color_d));
		vec3 center_tint = kind < 1.5
			? flower_center_color
			: (kind > 3.5 ? poppy_center_color : flower * 0.4);

		if (detailed_flowers) {
			float radius = length(head_disc);
			float theta = atan(head_disc.y, head_disc.x);
			float petal_count = (kind > 1.5 && kind < 2.5) ? 10.0 : 5.0;
			float crease = 0.5 + 0.5 * cos(theta * petal_count);
			float radial_shade = mix(0.68, 1.14, smoothstep(0.22, 0.92, radius));
			float petal_sep = mix(0.76, 1.06, smoothstep(0.0, 0.65, crease));
			float center_rad = kind < 1.5 ? 0.3 : (kind > 3.5 ? 0.28 : 0.25);
			float center_mask = 1.0 - smoothstep(center_rad - 0.05, center_rad + 0.04, radius);
			vec3 shaded_center = center_tint * mix(0.72, 1.14, 1.0 - smoothstep(0.0, center_rad, radius));
			vec3 open_flower = mix(flower * radial_shade * petal_sep, shaded_center, center_mask);
			vec3 bud_flower = mix(root_color * 1.45, flower * 0.88, smoothstep(0.28, 0.74, radius));

			flower = mix(open_flower, bud_flower, bud_flag);
		} else {
			flower = mix(flower, center_tint, is_center);
		}

		ALBEDO = flower;
		BACKLIGHT = flower * 0.35;
		// A flor branca acende um pouco: é ela que se vê primeiro no meio da relva.
		EMISSION = kind < 1.5 ? flower * 0.16 * (1.0 - night_glow) : vec3(0.0);
	} else if (ripeness >= 0.0) {
		float roll = fract(tint * 7.31 + blade_id * 3.77);
		vec3 ripe_ear = mix(ear_color, pale_ear_color, smoothstep(0.6, 1.0, ripeness + (roll - 0.5) * 0.3));
		float green = 1.0 - smoothstep(0.1, 0.55, ripeness + (roll - 0.5) * 0.25);
		vec3 stalk = mix(straw_root_color, straw_color, smoothstep(0.05, 0.85, tip));
		// Os grãos em fileiras, de perto.
		float grain = 0.86 + 0.24 * step(0.5, fract(tip * 34.0 + abs(blade_u - 0.5) * 1.6));
		vec3 ear = ripe_ear * mix(1.0, grain, 1.0 - smoothstep(4.0, 11.0, cam_distance));
		vec3 crop = mix(stalk, ear, is_center);

		crop = mix(crop, green_crop_color * (0.35 + 0.75 * tip), green * (1.0 - 0.35 * is_center));
		crop *= mix(0.86, 1.14, roll) * (1.0 + 0.3 * wave * tip);
		ALBEDO = mix(crop, dry_color * (0.7 + tip * 0.5), dryness);
		BACKLIGHT = vec3(0.45, 0.32, 0.1) * tip;
	} else {
		float near_detail = 1.0 - smoothstep(8.0, 16.0, cam_distance);
		float blade_roll = fract(tint * 7.31 + blade_id * 3.77);
		float dry_blade = smoothstep(0.76, 0.94, blade_roll) * (detailed_flowers ? 0.22 : 0.0);
		float clump_shift = mix(0.94, 1.06, fract(tint * 3.17 + blade_id * 1.9));
		float tip_light = smoothstep(0.66, 1.0, tip);
		vec3 blade = mix(root_color, mix(tip_color, sun_tip_color, tint * 0.6), smoothstep(0.0, 1.0, tip));

		blade = mix(blade, sun_tip_color * 1.12, tip_light * 0.28 * near_detail);
		blade *= mix(1.0, clump_shift, detailed_flowers ? 0.85 : 0.0);
		// A raiz fica dentro da massa, fresca e escura. Uma face larga suavemente
		// iluminada e outra em penumbra dão a impressão de pincel, não de riscos
		// luminosos. O tom do tufo é comum às seis folhas.
		vec3 anchored = mix(vec3(0.67, 0.76, 0.93), vec3(1.0), smoothstep(0.03, 0.68, tip));
		vec3 plane = mix(vec3(0.83, 0.89, 0.98), vec3(1.09, 1.035, 0.92),
				smoothstep(0.15, 0.85, blade_u));
		vec3 patch_tint = mix(vec3(0.89, 0.93, 1.0), vec3(1.06, 1.025, 0.95), tint);
		blade *= mix(vec3(1.0), anchored * plane * patch_tint, paint);
		blade = mix(blade, dry_color * (0.82 + 0.36 * tip), dry_blade);

		if (near_detail > 0.0) {
			float across = abs(blade_u - 0.5) * 2.0;
			float mid_rib = (1.0 - smoothstep(0.0, 0.24, across)) * (1.0 - smoothstep(0.82, 1.0, tip));
			float edge_groove = smoothstep(0.22, 0.48, across) * (1.0 - smoothstep(0.55, 0.95, across));

			float rib_detail = near_detail * mix(1.0, 0.35, paint);
			blade *= mix(1.0, 1.06, mid_rib * rib_detail) * mix(1.0, 0.96, edge_groove * rib_detail);
		}

		vec3 stem = mix(root_color * 0.92, tip_color * 0.72, tip);
		vec3 foliage = mix(blade, stem, is_stem) * tile_tint;

		foliage = mix(foliage * golden_green(), dry_color * (0.7 + tip * 0.5), dryness);
		ALBEDO = foliage;
		BACKLIGHT = vec3(0.25, 0.35, 0.12) * tip;
	}

	ALBEDO = in_gloom(mix(ALBEDO, CHAR_COLOR, smoothstep(0.0, 0.6, burn_share)) * under_cloud);
	BACKLIGHT *= (1.0 - burn_share) * (1.0 - gloom_amount);
	ROUGHNESS = 0.85;
	AO = mix(mix(0.92, 0.76, paint), 1.0, tip);
	AO_LIGHT_AFFECT = 0.6;
}
