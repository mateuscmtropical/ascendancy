shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

// Fogo e fumaça simulados (Mantaflow) tocados de um flipbook de 8x8 quadros, num quad virado para
// a câmera. O atlas é de dados (tools_src/bake_explosion_flipbooks.py): R = fumaça iluminada de
// cima, B = iluminada pela direita, G = calor do fogo, A = opacidade; R, G e B guardam a raiz
// quadrada. A cor nasce aqui: a fumaça pega a luz de verdade da cena (sol, céu, clarão) pesada
// pelo relevo assado, o calor passa por um gradiente de fogo e esfria com a idade, e a nuvem se
// desfaz das beiradas finas para dentro.
// Serve a partícula (idade e quadro vêm de INSTANCE_CUSTOM, opacidade de COLOR) e a malha solta
// (idade, quadro, opacidade e calor vêm dos uniforms de instância).

const float GRID = 8.0;
const float FRAME_COUNT = 64.0;
const float ALPHA_FLOOR = 0.04;

uniform sampler2D flipbook : filter_linear_mipmap, repeat_disable;
// Cor da fumaça pela idade (0 = recém-nascida, 1 = no fim) e do fogo pelo calor (0 = frio).
uniform sampler2D smoke_ramp : source_color, repeat_disable;
uniform sampler2D fire_ramp : source_color, repeat_disable;
// Loop: o último quadro emenda no primeiro. Sem loop, o flipbook para no último quadro.
uniform bool is_looping = false;
// Em pé: o quad só gira em torno do eixo vertical (cogumelo, coluna). Senão encara a câmera.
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
// Quanto da luz atravessa a fumaça fina vinda de trás.
uniform float back_light : hint_range(0.0, 1.0) = 0.25;
// Metros em que a fumaça some ao encostar no chão e ao chegar perto da câmera.
uniform float depth_fade_distance = 4.0;
uniform float near_fade_distance = 6.0;
// Fração do quadro que some em baixo e em cima (coluna que atravessa o quadro).
uniform vec2 vertical_fade = vec2(0.0, 0.0);
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

instance uniform float age = 0.0;
instance uniform float frame_progress = 0.0;
instance uniform float opacity = 1.0;
instance uniform float heat = 1.0;

varying float life;
varying float progress;
varying float fade;
varying float mirror;
varying vec3 baked_light;


mat4 face_camera(mat4 model, mat4 inverse_view) {
	vec3 scale = vec3(length(model[0].xyz), length(model[1].xyz), length(model[2].xyz));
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
			model[3]);
}


vec2 turn(vec2 point, float angle) {
	return vec2(
			point.x * cos(angle) - point.y * sin(angle),
			point.x * sin(angle) + point.y * cos(angle));
}


// Quadro do atlas: frame_index inteiro, da esquerda para a direita e de cima para baixo.
vec4 sample_frame(vec2 uv, float frame_index) {
	vec2 cell = vec2(mod(frame_index, GRID), floor(frame_index / GRID));

	return texture(flipbook, (cell + clamp(uv, 0.002, 0.998)) / GRID);
}


// Dois quadros vizinhos misturados: o movimento não pula de quadro em quadro.
vec4 sample_flipbook(vec2 uv, float play) {
	float position = is_looping ? fract(play) * FRAME_COUNT : clamp(play, 0.0, 1.0) * (FRAME_COUNT - 1.0);
	float current = floor(position);
	float next = is_looping ? mod(current + 1.0, FRAME_COUNT) : min(current + 1.0, FRAME_COUNT - 1.0);

	return mix(sample_frame(uv, current), sample_frame(uv, next), position - current);
}


void vertex() {
	mat4 facing = face_camera(MODEL_MATRIX, INV_VIEW_MATRIX);

	life = clamp(age + INSTANCE_CUSTOM.y, 0.0, 1.0);
	progress = frame_progress + INSTANCE_CUSTOM.z;
	fade = opacity * COLOR.a;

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
	float cooling = 1.0 - smoothstep(cool_from, cool_to, life);
	// A casca iluminada da nuvem esconde a brasa; ela aparece nas reentrâncias em sombra.
	float fire = clamp(
			packed.g * packed.g * heat_gain * heat * cooling * (1.0 - crust * lit_from_top), 0.0, 1.0);
	float erosion = smoothstep(dissolve_from, 1.0, life);
	// Desfaz das beiradas finas para dentro, mas macio: a borda da erosão é larga e o miolo
	// também vai ficando ralo.
	// O render deixa um resto de névoa quase invisível no quadro todo: abaixo do piso não há nuvem.
	float body = packed.a * smoothstep(ALPHA_FLOOR, ALPHA_FLOOR * 4.0, packed.a);
	float cover = body
			* smoothstep(erosion - dissolve_softness, erosion + dissolve_softness, packed.a + 0.001)
			* (1.0 - erosion * erosion);
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + VERTEX.z;
	float ends = smoothstep(0.0, max(vertical_fade.x, 0.0001), 1.0 - UV.y)
			* smoothstep(0.0, max(vertical_fade.y, 0.0001), UV.y);
	vec3 smoke = texture(smoke_ramp, vec2(life, 0.5)).rgb;
	vec3 flame = texture(fire_ramp, vec2(fire, 0.5)).rgb;

	baked_light = vec3(lit_from_top, lit_from_side, packed.a);
	// Onde o fogo ainda arde a fumaça não aparece: só brilha.
	ALBEDO = smoke * (1.0 - fire);
	EMISSION = flame * fire * fire_energy;
	AO = mix(0.3, 1.0, lit_from_top);
	ALPHA = clamp(max(cover * density, fire * body), 0.0, 1.0)
			* fade
			* ends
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
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (relief + through) * light_gain / PI;
}
