shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, specular_disabled;

// Novelo de fumaça e poeira das partículas do estouro da bola de fogo (features/combat/fireball.tscn,
// Burst/Smoke e Burst/Dust). Cartão virado para a câmera como o billboard de partícula do motor
// (gira pelo ângulo da partícula em INSTANCE_CUSTOM.x), mas desenhado no estilo do jogo: contorno
// encaroçado de borda dura, luz em faixas de uma esfera falsa vinda de cima, sombra colorida e linha
// escura na borda. A cor e a opacidade vêm da rampa da partícula (COLOR): em vez de ficar
// translúcido, o novelo some subindo o recorte e se desfaz em pedaços pelas beiradas.

// Tom multiplicado pela cor da rampa (o mesmo do material padrão que estava aqui antes).
uniform vec3 tint : source_color = vec3(0.3, 0.22, 0.24);
// Luz falsa no espaço do mundo (de cima e um pouco de lado), em faixas.
uniform vec3 light_direction = vec3(0.35, 1.0, 0.25);
uniform float light_bands = 3.0;
uniform float band_softness : hint_range(0.0, 0.25) = 0.04;
// Multiplica a cor da rampa no lado sem luz e no lado com luz (sombra colorida, nunca cinza).
uniform vec3 shadow_tint : source_color = vec3(0.55, 0.4, 0.52);
uniform float lit_boost = 1.15;
// Linha escura na borda: largura em densidade e quanto escurece a cor.
uniform float outline_width : hint_range(0.0, 0.3) = 0.08;
uniform float outline_darkness : hint_range(0.0, 1.0) = 0.35;
// Caroços da borda: raio médio do contorno no cartão e quanto ele varia.
uniform float lump_radius : hint_range(0.3, 1.0) = 0.62;
uniform float lump_depth : hint_range(0.0, 0.4) = 0.16;
// Quanto da beirada se desfaz em pedaços enquanto o novelo some.
uniform float erosion : hint_range(0.0, 0.6) = 0.3;
// Faixa de densidade em que a beirada se desmancha: 0 é o recorte duro do desenho; a poeira de um
// piso de pedra não tem beirada nenhuma (fireball.tscn, stone_dust).
uniform float edge_softness : hint_range(0.0, 1.0) = 0.0;
// Opacidade do miolo (um quase nada de transparência para a fumaça não virar parede).
uniform float body_opacity : hint_range(0.0, 1.0) = 0.9;
// Distância em que o cartão some macio contra o chão e o que estiver atrás dele.
uniform float proximity_fade_distance = 0.8;
// Perto da câmera o novelo é comido pelas beiradas como quando acaba: inteiro, um só cartão desses
// cobria a tela de preto num lugar fechado. É a distância da câmera ao meio dele, em meios lados:
// some de near_fade.x para dentro, inteiro de near_fade.y em diante.
uniform vec2 near_fade = vec2(1.2, 2.6);
// Abaixo disto de novelo o que sobrou do miolo apaga, em vez de ficar uma bolinha no ar.
uniform float last_scrap : hint_range(0.0, 0.5) = 0.12;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

varying flat float seed;
// Quanto do novelo a distância da câmera deixa (0 a 1).
varying flat float near_share;
varying vec3 view_right;
varying vec3 view_up;


float banded(float value, float bands) {
	float scaled = value * bands;

	return clamp((floor(scaled) + smoothstep(0.5 - band_softness, 0.5 + band_softness, fract(scaled)))
			/ bands, 0.0, 1.0);
}


// Raio do contorno na direção do ângulo: três ondas de lóbulos deslocadas pela semente.
float lumpy_radius_at(float angle) {
	float lobes = sin(angle * 5.0 + seed) * 0.5 + sin(angle * 3.0 + seed * 2.1) * 0.35
			+ sin(angle * 8.0 + seed * 3.7) * 0.15;

	return lump_radius * (1.0 + lump_depth * lobes);
}


// Manchas que comem a beirada quando o novelo some (só aritmética, sem textura).
float erosion_at(vec2 point) {
	return sin(point.x * 7.0 + seed * 1.9) * sin(point.y * 6.0 + seed * 1.3)
			+ 0.5 * sin((point.x + point.y) * 11.0 + seed * 4.1);
}


void vertex() {
	float angle = INSTANCE_CUSTOM.x;
	mat4 facing = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	mat4 spin = mat4(vec4(cos(angle), -sin(angle), 0.0, 0.0), vec4(sin(angle), cos(angle), 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	mat4 keep_scale = mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));

	MODELVIEW_MATRIX = VIEW_MATRIX * facing * spin * keep_scale;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	seed = float(INSTANCE_ID % 97) * 0.61;
	near_share = smoothstep(near_fade.x, near_fade.y,
			length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz) / (0.5 * length(MODEL_MATRIX[0].xyz)));
	view_right = normalize(mat3(MODELVIEW_MATRIX) * vec3(1.0, 0.0, 0.0));
	view_up = normalize(mat3(MODELVIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
}


void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	float density = 1.0 - length(point) / lumpy_radius_at(atan(point.y, point.x));
	float left = COLOR.a * near_share;
	float fading = 1.0 - left;
	float cut = fading - erosion * fading * erosion_at(point) * 0.5;
	float pixel = max(fwidth(density), 0.002);
	float coverage = smoothstep(cut - pixel, cut + pixel + edge_softness, density);
	float outline = 1.0 - smoothstep(cut + outline_width - pixel, cut + outline_width + pixel, density);
	float bulge = sqrt(clamp(1.0 - dot(point, point) / (lump_radius * lump_radius), 0.0, 1.0));
	vec3 normal_view = normalize(point.x * view_right - point.y * view_up + bulge * vec3(0.0, 0.0, 1.0));
	vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(normal_view, 0.0)).xyz);
	float facing_light = dot(normal_world, normalize(light_direction)) * 0.5 + 0.5;
	vec3 base = COLOR.rgb * tint;
	vec3 lit = base * mix(shadow_tint, vec3(lit_boost), banded(facing_light, light_bands));
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = VERTEX.z - scene_point.z / scene_point.w;
	float contact = clamp(behind / proximity_fade_distance, 0.0, 1.0);

	ALBEDO = mix(lit, base * outline_darkness, outline);
	ALPHA = coverage * body_opacity * contact * smoothstep(0.0, last_scrap, left);
}
