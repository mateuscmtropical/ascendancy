shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

// Fogo e fumaça simulados (Mantaflow) tocados de um flipbook de 8x8 quadros, num quad virado para
// a câmera. O atlas é de dados (tools_src/bake_explosion_flipbooks.py): R = fumaça iluminada de
// cima, B = iluminada pela direita, G = calor do fogo, A = opacidade; R, G e B guardam a raiz
// quadrada. A cor nasce aqui: a fumaça pega a luz de verdade da cena (sol, céu, clarão) pesada
// pelo relevo assado, o calor passa por um gradiente de fogo e esfria com a idade, e a nuvem se
// desfaz das beiradas finas para dentro.
// Serve a partícula (idade e quadro vêm de INSTANCE_CUSTOM, opacidade de COLOR), a malha solta
// (idade, quadro, opacidade e calor vêm dos uniforms de instância) e o MultiMesh do chapéu do
// cogumelo (features/destruction/cap_puff_layout.gd), cujos novelos rolam: cada um dá a volta num
// círculo em pé (para fora por cima, para dentro por baixo), como o anel de vórtice de verdade.
// Cel (cel_cut 1, o padrão das camadas da explosão): a opacidade assada vira recorte duro com um
// contorno fino escuro, o calor cai em faixas chapadas da rampa de fogo, a borda da bola de fogo
// se rasga em línguas pontudas (tongue_*) e, esfriando, a brasa fecha em placas de crosta de lava
// com fendas acesas (lava_crust, crust_*), tudo de uma amostra de textura cada, sem laço.

const float GRID = 8.0;
const float FRAME_COUNT = 64.0;
const float ALPHA_FLOOR = 0.04;
// Mip mais grosso que o flipbook usa: além dele um quadro do atlas vaza no vizinho (riscos no
// quad muito achatado). CELL_MARGIN é meio texel desse mip num quadro de 256 pixels.
const float COARSEST_MIP = 3.0;
const float CELL_MARGIN = 0.016;
// Faixa da borda do quad em que a nuvem some: a simulação encosta na parede do domínio e, sem
// isso, o recorte reto do quadro aparece como um cartão no céu.
const float EDGE_FEATHER = 0.14;
// O corpo do cogumelo pisa no chão da simulação: em vez do corte reto, o fundo dele sai em gomos,
// de até FOOT_LOBES da altura do quad.
const float FOOT_LOBES = 0.045;
// Calor das línguas da borda: cai na faixa laranja da rampa de fogo.
const float TONGUE_HEAT = 0.3;

uniform sampler2D flipbook : filter_linear_mipmap, repeat_disable;
// Folga vazia em volta da nuvem em cada quadro (tools_src/flipbook_margins.py): um ponto por quadro,
// esquerda, cima, direita e baixo. O quad encolhe até a nuvem; sem a tabela ele fica inteiro.
uniform sampler2D frame_margins : filter_nearest, repeat_disable, hint_default_transparent;
// Cor da fumaça pela idade (0 = recém-nascida, 1 = no fim) e do fogo pelo calor (0 = frio).
uniform sampler2D smoke_ramp : source_color, repeat_disable;
uniform sampler2D fire_ramp : source_color, repeat_disable;
// Loop: o último quadro emenda no primeiro. Sem loop, o flipbook para no último quadro.
uniform bool is_looping = false;
// Em pé: o quad só gira em torno do eixo vertical (corpo do cogumelo). Senão encara a câmera.
uniform bool stays_upright = false;
uniform float fire_energy = 6.0;
uniform float heat_gain = 1.0;
// Quanto a casca de fumaça já iluminada tapa a brasa de dentro (0 = brasa por igual).
uniform float crust : hint_range(0.0, 1.0) = 0.0;
// Idade em que o fogo começa a esfriar e idade em que já é só fumaça.
uniform float cool_from : hint_range(0.0, 1.0) = 0.1;
uniform float cool_to : hint_range(0.0, 1.0) = 0.6;
// Partícula: fração da vida em que o novelo aparece (0 = já nasce inteiro; malha solta usa 0).
uniform float appear_until : hint_range(0.0, 1.0) = 0.0;
// Idade em que a nuvem começa a se desfazer.
uniform float dissolve_from : hint_range(0.0, 1.0) = 0.7;
uniform float dissolve_softness : hint_range(0.02, 0.5) = 0.3;
uniform float density : hint_range(0.0, 2.0) = 1.0;
uniform float light_gain = 1.0;
// Quanto o relevo assado pesa na luz (1 = inteiro; menos = novelo mais liso, sem covas escuras).
uniform float relief_depth : hint_range(0.0, 1.0) = 1.0;
// Quanto da luz atravessa a fumaça fina vinda de trás.
uniform float back_light : hint_range(0.0, 1.0) = 0.25;
// Metros em que a fumaça some ao encostar no chão e ao chegar perto da câmera.
uniform float depth_fade_distance = 4.0;
uniform float near_fade_distance = 6.0;
// Novelo do chapéu (MultiMesh de CapPuffLayout): a posição nasce aqui, em larguras do chapéu (a
// escala do nó). COLOR = (raio da volta, lado do quad, distância da linha do anel ao eixo, ângulo
// em torno do eixo de 0 a 1); INSTANCE_CUSTOM.w = fase da volta (0 a 1). Raio negativo: novelo
// parado (cúpula). A volta é achatada na altura por orbit_flatness.
uniform bool rolls_as_cap = false;
uniform float orbit_flatness : hint_range(0.1, 1.5) = 0.85;
// Cor de quem passa por baixo do chapéu (1 = igual à de cima) e quanto da vida a brasa dura a
// mais lá embaixo, onde o chapéu engole a coluna quente.
uniform float underside_shade : hint_range(0.0, 1.0) = 1.0;
uniform float underside_heat : hint_range(0.0, 1.0) = 0.0;
// Cel: em quantas faixas a luz da fumaça e a cor do fogo se quebram (0 = contínuo), como o resto do
// jogo; a borda de cada faixa é macia. A sombra da fumaça puxa para shadow_tint, nunca para cinza.
uniform float light_bands = 3.0;
uniform float fire_bands = 4.0;
uniform vec3 shadow_tint : source_color = vec3(0.46, 0.27, 0.4);
// Névoa própria, mais rala que a da cena: a nuvem é enorme e a névoa normal comia metade dela a
// 400 m, deixando tudo lavado.
uniform float haze_density = 0.00015;
uniform vec3 haze_color : source_color = vec3(0.8, 0.87, 0.95);
// Quanto a luz do céu (ambiente, azul) clareia a fumaça: menos que 1 deixa o lado sem sol escuro
// e quente contra o céu claro, em vez de lilás lavado; o sol direto não muda.
uniform float sky_light_share : hint_range(0.0, 1.0) = 1.0;
// Quanto as luzes pontuais (a luz da bola de fogo, logo ali dentro) clareiam a fumaça: inteira, a
// luz de dentro lavava o chapéu de creme; o sol segue inteiro.
uniform float point_light_share : hint_range(0.0, 1.0) = 1.0;
// Teto de cada luz pontual (o canal mais forte dela): a do próprio estouro nasce dentro da fumaça e
// pintava os novelos de amarelo chapado. O padrão não corta nada.
uniform float most_lamp = 1000.0;
// Largura da borda de cada faixa de luz e de fogo (0,1 = macia; perto de 0 = degrau de desenho).
uniform float band_softness : hint_range(0.0, 0.25) = 0.1;
// Recorte duro: 0 = nuvem translúcida de antes, 1 = forma chapada recortada em cut_level da
// opacidade assada; desfazer e sumir sobem o recorte (a forma encolhe pelas beiradas finas, sem
// ficar transparente). O contorno tem outline_pixels de largura na tela e acende com o fogo.
uniform float cel_cut : hint_range(0.0, 1.0) = 0.0;
uniform float cut_level : hint_range(0.01, 0.9) = 0.3;
uniform float outline_pixels = 1.5;
uniform vec3 outline_color : source_color = vec3(0.3, 0.07, 0.06);
uniform float outline_glow = 1.2;
// Calor abaixo de fire_cut é fumaça; acima, fogo chapado (só no recorte duro).
uniform float fire_cut : hint_range(0.0, 1.0) = 0.12;
// Línguas na borda: ruído sem emenda lido em volta do centro do quad (tongue_turns repetições por
// volta), esticado para fora e correndo para fora com o tempo; tongue_reach é quanto ele empurra
// a opacidade perto da borda (0 = borda lisa).
uniform sampler2D tongue_noise : filter_linear_mipmap, repeat_enable;
uniform float tongue_reach : hint_range(0.0, 1.0) = 0.0;
uniform float tongue_turns = 5.0;
uniform float tongue_stretch = 0.35;
uniform float tongue_speed = 0.35;
// Crosta de lava: ruído celular sem emenda (distância até a borda da célula: perto de 0 é fenda).
// A crosta fecha entre crust_window.x e .y da vida do calor; as placas vão de crust_color (quentes,
// ainda acesas) a cold_crust_color (pedra escura que só pega a luz da cena); as fendas ficam com
// a cor do fogo e afinam até sumir.
uniform sampler2D crust_cells : filter_linear_mipmap, repeat_enable;
uniform float lava_crust : hint_range(0.0, 1.0) = 0.0;
uniform vec2 crust_window = vec2(0.15, 0.5);
uniform float crust_scale = 2.5;
uniform float crack_width : hint_range(0.0, 0.5) = 0.16;
uniform vec3 crust_color : source_color = vec3(0.85, 0.3, 0.06);
uniform vec3 cold_crust_color : source_color = vec3(0.24, 0.13, 0.12);
uniform float crust_glow = 0.9;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

instance uniform float age = 0.0;
instance uniform float frame_progress = 0.0;
instance uniform float opacity = 1.0;
instance uniform float heat = 1.0;
// Voltas que o chapéu já rolou.
instance uniform float roll = 0.0;
// Quanto da crosta essa explosão ganha (MushroomCloud: nada na carga fraca).
instance uniform float crust_strength = 1.0;

varying float life;
varying float progress;
varying float fade;
varying float mirror;
// 1 = no alto do chapéu, 0 = por baixo dele.
varying float crown;
varying vec3 baked_light;


mat4 face_camera(vec3 scale, vec3 center, mat4 inverse_view) {
	vec3 right = normalize(inverse_view[0].xyz);
	vec3 up = normalize(inverse_view[1].xyz);
	vec3 forward = normalize(inverse_view[2].xyz);

	if (stays_upright) {
		up = vec3(0.0, 1.0, 0.0);
		right = normalize(cross(up, inverse_view[2].xyz));
		forward = cross(right, up);
	}

	return mat4(
			vec4(right * scale.x, 0.0),
			vec4(up * scale.y, 0.0),
			vec4(forward * scale.z, 0.0),
			vec4(center, 1.0));
}


// Centro do novelo do chapéu, em larguras do chapéu: sai do eixo por cima e volta por baixo.
vec3 cap_puff_center(vec4 placement, float phase) {
	float around = placement.a * TAU;
	float reach = abs(placement.r);
	vec3 outward = vec3(cos(around), 0.0, sin(around));

	return outward * (placement.b + reach * cos(phase))
			+ vec3(0.0, reach * sin(phase) * orbit_flatness, 0.0);
}


// Quebra value (0..1) em bands faixas com a borda macia; bands < 1 deixa como está.
float banded(float value, float bands) {
	float scaled = value * bands;

	if (bands < 1.0) {
		return value;
	}

	return clamp((floor(scaled) + smoothstep(0.5 - band_softness, 0.5 + band_softness, fract(scaled)))
			/ bands, 0.0, 1.0);
}


vec2 turn(vec2 point, float angle) {
	return vec2(
			point.x * cos(angle) - point.y * sin(angle),
			point.x * sin(angle) + point.y * cos(angle));
}


// Quadro do atlas: frame_index inteiro, da esquerda para a direita e de cima para baixo.
vec4 sample_frame(vec2 uv, float frame_index, float mip) {
	vec2 cell = vec2(mod(frame_index, GRID), floor(frame_index / GRID));

	return textureLod(flipbook, (cell + clamp(uv, CELL_MARGIN, 1.0 - CELL_MARGIN)) / GRID, mip);
}


// Os dois quadros que play mistura e quanto já é do segundo.
vec3 frames_at(float play) {
	float position = is_looping ? fract(play) * FRAME_COUNT : clamp(play, 0.0, 1.0) * (FRAME_COUNT - 1.0);
	float current = floor(position);
	float next = is_looping ? mod(current + 1.0, FRAME_COUNT) : min(current + 1.0, FRAME_COUNT - 1.0);

	return vec3(current, next, position - current);
}


// A folga que os dois quadros têm em comum.
vec4 margins_at(float play) {
	vec3 frames = frames_at(play);
	vec4 of_current = textureLod(frame_margins, vec2((frames.x + 0.5) / FRAME_COUNT, 0.5), 0.0);
	vec4 of_next = textureLod(frame_margins, vec2((frames.y + 0.5) / FRAME_COUNT, 0.5), 0.0);

	return min(of_current, of_next);
}


// Dois quadros vizinhos misturados: o movimento não pula de quadro em quadro.
vec4 sample_flipbook(vec2 uv, float play) {
	vec3 frames = frames_at(play);
	float current = frames.x;
	float next = frames.y;
	float blend = frames.z;
	vec2 atlas_size = vec2(textureSize(flipbook, 0));
	vec2 texels_per_pixel = max(abs(dFdx(uv)), abs(dFdy(uv))) * atlas_size / GRID;
	float mip = clamp(log2(max(texels_per_pixel.x, texels_per_pixel.y)), 0.0, COARSEST_MIP);
	vec4 current_sample = sample_frame(uv, current, mip);

	if (blend <= 0.001 || current == next) {
		return current_sample;
	}

	return mix(current_sample, sample_frame(uv, next, mip), blend);
}


// Quanto as línguas empurram a opacidade em uv: nada no miolo, cheio perto da borda do quad. O
// ruído vira crista (1 - |2n - 1|, ao cubo): picos finos e pontudos para fora, vales largos.
float rim_tongues(vec2 uv) {
	vec2 from_center = uv - 0.5;
	float around = atan(from_center.y, from_center.x) / TAU + 0.5;
	float reach = length(from_center);
	vec2 noise_uv = vec2(around * tongue_turns, reach * tongue_stretch - TIME * tongue_speed);
	float ridge = 1.0 - abs(texture(tongue_noise, noise_uv).r * 2.0 - 1.0);

	return (ridge * ridge * ridge - 0.3) * tongue_reach * smoothstep(0.08, 0.4, reach);
}


// Altura do fundo da nuvem em pé em across (0 a 1 do quad): gomos largos com outros menores por cima,
// que andam devagar enquanto ela cresce.
float foot_height(float across) {
	float broad = abs(sin(across * 21.0 + progress * 5.0));
	float small = abs(sin(across * 47.0 - progress * 8.0));

	return FOOT_LOBES * (1.0 - broad * 0.7 - small * 0.3);
}


// 1 nas fendas da crosta, 0 nas placas; a fenda segue o relevo assado (a placa parece curva).
float crust_crack(vec2 uv, vec2 relief, float closing) {
	vec2 cell_uv = uv * crust_scale + (relief - 0.5) * 0.35;
	float to_edge = texture(crust_cells, cell_uv).r;
	float width = crack_width * mix(1.0, 0.35, closing);
	float soft = max(fwidth(to_edge), 0.002);

	return 1.0 - smoothstep(width - soft, width + soft, to_edge);
}


void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 center = MODEL_MATRIX[3].xyz;
	float roll_phase = (INSTANCE_CUSTOM.w - (COLOR.r < 0.0 ? 0.0 : roll)) * TAU;

	crown = 1.0;
	fade = opacity * COLOR.a;

	if (rolls_as_cap) {
		center += mat3(MODEL_MATRIX) * cap_puff_center(COLOR, roll_phase);
		scale *= COLOR.g;
		crown = smoothstep(-0.75, 0.75, sin(roll_phase));
		fade = opacity;
	}

	life = clamp(age + INSTANCE_CUSTOM.y, 0.0, 1.0);
	progress = frame_progress + INSTANCE_CUSTOM.z;

	if (appear_until > 0.0) {
		fade *= smoothstep(0.0, appear_until, INSTANCE_CUSTOM.y);
	}

	// Quad apagado encolhe a zero no vértice: custo zero de preenchimento.
	if (fade <= 0.001) {
		scale = vec3(0.0);
	}

	mat4 facing = face_camera(scale, center, INV_VIEW_MATRIX);

	// Metade das partículas sai espelhada (o ângulo sorteado decide), para não repetir.
	mirror = fract(INSTANCE_CUSTOM.x * 7.31) > 0.5 ? -1.0 : 1.0;

	// O quad tem lado 1: andar na textura é andar o mesmo tanto na malha.
	vec4 margins = margins_at(progress);
	vec2 whole_uv = UV;

	margins = mirror < 0.0 ? margins.zyxw : margins;
	UV = mix(margins.xy, 1.0 - margins.zw, UV);
	VERTEX.xy += vec2(UV.x - whole_uv.x, whole_uv.y - UV.y);
	VERTEX.xy = turn(VERTEX.xy, INSTANCE_CUSTOM.x);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	vec2 uv = vec2(mirror < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	vec4 packed = sample_flipbook(uv, progress);
	float lit_from_top = packed.r * packed.r;
	float lit_from_side = packed.b * packed.b;
	float heat_life = life - (1.0 - crown) * underside_heat;
	float cooling = 1.0 - smoothstep(cool_from, cool_to, heat_life);
	// A casca iluminada da nuvem esconde a brasa, que fica nas reentrâncias em sombra; a casca
	// não nasce pronta: o novelo sai aceso por inteiro e vai fechando.
	float crusting = crust * lit_from_top * smoothstep(0.0, cool_to, heat_life);
	// As línguas da borda (onde a opacidade assada é rala) ardem como a casca laranja do fogo
	// enquanto ele está quente, em vez de virar fumaça.
	float tongue_fire = tongue_reach > 0.0
			? (1.0 - smoothstep(cut_level * 0.5, cut_level * 2.0, packed.a)) * heat * cooling
			: 0.0;
	float ember = clamp(
			max(packed.g * packed.g * heat_gain * heat * cooling * (1.0 - crusting),
					tongue_fire * TONGUE_HEAT),
			0.0, 1.0);
	float erosion = smoothstep(dissolve_from, 1.0, life);
	// O render deixa um resto de névoa quase invisível no quadro todo: abaixo do piso não há nuvem.
	float foot = stays_upright ? foot_height(UV.x) : 0.0;
	vec2 edge_distance = min(UV, 1.0 - UV - vec2(0.0, foot));
	float edge = smoothstep(0.0, EDGE_FEATHER, edge_distance.x)
			* smoothstep(0.0, EDGE_FEATHER, edge_distance.y);
	// As línguas só saem de onde já há nuvem (a borda macia assada), nunca do vazio.
	float shape = packed.a
			+ (tongue_reach > 0.0 ? rim_tongues(uv) * smoothstep(0.01, cut_level, packed.a) : 0.0);
	float body = shape * smoothstep(ALPHA_FLOOR, ALPHA_FLOOR * 4.0, shape) * edge;
	// Desfaz das beiradas finas para dentro, mas macio: a borda da erosão é larga e o miolo
	// também vai ficando ralo.
	float soft_cover = body
			* smoothstep(erosion - dissolve_softness, erosion + dissolve_softness, shape + 0.001)
			* (1.0 - erosion * erosion);
	// Recorte duro: sumir e desfazer sobem o nível do recorte em vez de deixar translúcido.
	float vanish = 1.0 - (1.0 - erosion) * fade;
	float level = mix(cut_level, 1.0, vanish);
	float shape_edge = shape * edge;
	float pixel = max(fwidth(shape_edge), 0.0005);
	float hard_cover = smoothstep(level - pixel * 0.5, level + pixel * 0.5, shape_edge);
	float ember_pixel = max(fwidth(ember), 0.002);
	// O resto de calor fraco some na fumaça em vez de tingir o novelo inteiro de vermelho fosco.
	float soft_fire = ember * smoothstep(0.05, 0.4, ember);
	float hard_fire = smoothstep(fire_cut - ember_pixel, fire_cut + ember_pixel, ember);
	float fire = mix(soft_fire, hard_fire, cel_cut);
	float cover = mix(clamp(max(soft_cover * density, fire * body), 0.0, 1.0), hard_cover,
			cel_cut);
	float base_alpha = cover * mix(fade, 1.0, cel_cut);

	// Pixel fora da nuvem sai antes da profundidade, rampas, crosta e luz (evita overdraw).
	if (base_alpha <= 0.001) {
		discard;
	}

	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + VERTEX.z;
	float final_alpha = base_alpha
			* smoothstep(0.0, depth_fade_distance, behind)
			* smoothstep(0.0, near_fade_distance, -VERTEX.z - 0.5);

	if (final_alpha <= 0.001) {
		discard;
	}

	float outline = (1.0 - smoothstep(level, level + pixel * outline_pixels, shape_edge))
			* hard_cover * cel_cut;
	float heat_band = banded(mix(soft_fire, ember, cel_cut), fire_bands);
	float closing = lava_crust * crust_strength
			* smoothstep(crust_window.x, crust_window.y, heat_life);
	float crack = (closing > 0.0 && fire > 0.001) ? crust_crack(uv, packed.rb, closing) : 1.0;
	float plate = (1.0 - crack) * closing * fire;
	vec3 smoke = texture(smoke_ramp, vec2(life, 0.5)).rgb;
	vec3 flame = texture(fire_ramp, vec2(heat_band, 0.5)).rgb;
	vec3 plate_color = mix(cold_crust_color, crust_color, cooling);
	float haze = 1.0 - exp(-length(VERTEX) * haze_density);

	baked_light = vec3(lit_from_top, lit_from_side, packed.a);
	// Onde o fogo ainda arde a fumaça não aparece: só brilha. A placa de crosta é pedra quente:
	// pega a luz da cena e só a brasa por dentro ainda brilha um pouco.
	ALBEDO = mix(smoke * (1.0 - fire) * mix(underside_shade, 1.0, crown), plate_color, plate);
	EMISSION = mix(flame * fire * fire_energy, plate_color * crust_glow * cooling, plate);
	ALBEDO = mix(ALBEDO, outline_color * 0.5, outline);
	EMISSION = mix(EMISSION, outline_color * outline_glow * fire, outline);
	AO = mix(1.0, mix(0.3, 1.0, banded(lit_from_top, light_bands)), relief_depth)
			* mix(underside_shade, 1.0, crown)
			* sky_light_share;
	FOG = vec4(haze_color, haze);
	ALPHA = final_alpha;
}


void light() {
	// LIGHT vem no espaço da câmera: x positivo é luz vindo da direita da tela.
	float from_side = LIGHT.x * mirror;
	float from_baked_side = clamp(from_side, 0.0, 1.0);
	float from_other_side = clamp(-from_side, 0.0, 1.0);
	float other_side = clamp(baked_light.x * 1.6 - baked_light.y * 0.8, 0.0, 1.0);
	float relief = mix(baked_light.x, baked_light.y, from_baked_side * 0.8);
	float through = (1.0 - baked_light.z) * clamp(-LIGHT.z, 0.0, 1.0) * back_light;
	float share = LIGHT_IS_DIRECTIONAL ? 1.0 : point_light_share;
	vec3 reaching = LIGHT_COLOR * ATTENUATION / PI;

	if (!LIGHT_IS_DIRECTIONAL) {
		float brightest = max(max(reaching.r, reaching.g), max(reaching.b, 0.001));

		reaching *= min(most_lamp / brightest, 1.0);
	}

	relief = mix(relief, other_side, from_other_side * 0.8);
	relief = banded(mix(0.7, relief, relief_depth), light_bands);
	DIFFUSE_LIGHT += reaching * mix(shadow_tint * 0.35, vec3(1.0), relief + through)
			* light_gain * share;
}
