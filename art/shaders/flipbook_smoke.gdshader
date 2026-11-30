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

uniform sampler2D flipbook : filter_linear_mipmap, repeat_disable;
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
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

instance uniform float age = 0.0;
instance uniform float frame_progress = 0.0;
instance uniform float opacity = 1.0;
instance uniform float heat = 1.0;
// Voltas que o chapéu já rolou.
instance uniform float roll = 0.0;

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

	return clamp((floor(scaled) + smoothstep(0.4, 0.6, fract(scaled))) / bands, 0.0, 1.0);
}


vec2 turn(vec2 point, float angle) {
	return vec2(
			point.x * cos(angle) - point.y * sin(angle),
			point.x * sin(angle) + point.y * cos(angle));
}


// Quadro do atlas: frame_index inteiro, da esquerda para a direita e de cima para baixo.
vec4 sample_frame(vec2 uv, float frame_index) {
	vec2 cell = vec2(mod(frame_index, GRID), floor(frame_index / GRID));

	vec2 atlas_size = vec2(textureSize(flipbook, 0));
	vec2 texels_per_pixel = max(abs(dFdx(uv)), abs(dFdy(uv))) * atlas_size / GRID;
	float mip = clamp(log2(max(texels_per_pixel.x, texels_per_pixel.y)), 0.0, COARSEST_MIP);

	return textureLod(flipbook, (cell + clamp(uv, CELL_MARGIN, 1.0 - CELL_MARGIN)) / GRID, mip);
}


// Dois quadros vizinhos misturados: o movimento não pula de quadro em quadro.
vec4 sample_flipbook(vec2 uv, float play) {
	float position = is_looping ? fract(play) * FRAME_COUNT : clamp(play, 0.0, 1.0) * (FRAME_COUNT - 1.0);
	float current = floor(position);
	float next = is_looping ? mod(current + 1.0, FRAME_COUNT) : min(current + 1.0, FRAME_COUNT - 1.0);

	return mix(sample_frame(uv, current), sample_frame(uv, next), position - current);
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

	mat4 facing = face_camera(scale, center, INV_VIEW_MATRIX);

	life = clamp(age + INSTANCE_CUSTOM.y, 0.0, 1.0);
	progress = frame_progress + INSTANCE_CUSTOM.z;

	if (appear_until > 0.0) {
		fade *= smoothstep(0.0, appear_until, INSTANCE_CUSTOM.y);
	}

	// Metade das partículas sai espelhada (o ângulo sorteado decide), para não repetir.
	mirror = fract(INSTANCE_CUSTOM.x * 7.31) > 0.5 ? -1.0 : 1.0;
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
	float ember = clamp(
			packed.g * packed.g * heat_gain * heat * cooling * (1.0 - crusting), 0.0, 1.0);
	// O resto de calor fraco some na fumaça em vez de tingir o novelo inteiro de vermelho fosco.
	float fire = ember * smoothstep(0.05, 0.4, ember);
	float erosion = smoothstep(dissolve_from, 1.0, life);
	// Desfaz das beiradas finas para dentro, mas macio: a borda da erosão é larga e o miolo
	// também vai ficando ralo.
	// O render deixa um resto de névoa quase invisível no quadro todo: abaixo do piso não há nuvem.
	vec2 edge_distance = min(UV, 1.0 - UV);
	float edge = smoothstep(0.0, EDGE_FEATHER, edge_distance.x)
			* smoothstep(0.0, EDGE_FEATHER, edge_distance.y);
	float body = packed.a * smoothstep(ALPHA_FLOOR, ALPHA_FLOOR * 4.0, packed.a) * edge;
	float cover = body
			* smoothstep(erosion - dissolve_softness, erosion + dissolve_softness, packed.a + 0.001)
			* (1.0 - erosion * erosion);
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + VERTEX.z;
	vec3 smoke = texture(smoke_ramp, vec2(life, 0.5)).rgb;
	vec3 flame = texture(fire_ramp, vec2(banded(fire, fire_bands), 0.5)).rgb;
	float haze = 1.0 - exp(-length(VERTEX) * haze_density);

	baked_light = vec3(lit_from_top, lit_from_side, packed.a);
	// Onde o fogo ainda arde a fumaça não aparece: só brilha.
	ALBEDO = smoke * (1.0 - fire) * mix(underside_shade, 1.0, crown);
	EMISSION = flame * fire * fire_energy;
	AO = mix(1.0, mix(0.3, 1.0, banded(lit_from_top, light_bands)), relief_depth)
			* mix(underside_shade, 1.0, crown)
			* sky_light_share;
	FOG = vec4(haze_color, haze);
	ALPHA = clamp(max(cover * density, fire * body), 0.0, 1.0)
			* fade
			* smoothstep(0.0, depth_fade_distance, behind)
			* smoothstep(0.0, near_fade_distance, -VERTEX.z - 0.5);
}


void light() {
	// LIGHT vem no espaço da câmera: x positivo é luz vindo da direita da tela.
	float from_side = LIGHT.x * mirror;
	float from_baked_side = clamp(from_side, 0.0, 1.0);
	float from_other_side = clamp(-from_side, 0.0, 1.0);
	float other_side = clamp(baked_light.x * 1.6 - baked_light.y * 0.8, 0.0, 1.0);
	float relief = mix(baked_light.x, baked_light.y, from_baked_side * 0.8);
	float through = (1.0 - baked_light.z) * clamp(-LIGHT.z, 0.0, 1.0) * back_light;

	relief = mix(relief, other_side, from_other_side * 0.8);
	relief = banded(mix(0.7, relief, relief_depth), light_bands);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(shadow_tint * 0.35, vec3(1.0), relief + through)
			* light_gain / PI;
}
