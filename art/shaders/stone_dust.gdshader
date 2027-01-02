shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

// Poeira fina que uma explosão (features/combat/fireball.tscn) ou um corpo que cai (FallDust) levanta
// de um piso de pedra; o material é art/vfx/stone_dust.tres. Cada partícula é uma bola de névoa
// achatada, e não um desenho num cartão: a opacidade é quanto dela a vista atravessa até o que está
// atrás. Por isso não tem contorno, e onde encosta no piso ou numa parede acaba em curva, sem a linha
// reta de um cartão cortado pelo chão. A fumaça assada do cogumelo (flipbook_smoke.gdshader), opaca
// até a beira e de base reta, parecia aqui papel recortado. A malha é um quad de lado 1: o tamanho é
// o da partícula. A luz é a do cenário, com teto por lâmpada.

uniform vec3 pale : source_color = vec3(0.5, 0.45, 0.45);
uniform float density : hint_range(0.0, 1.0) = 0.6;
// Altura da bola, em partes da largura: a poeira corre rente ao piso.
uniform float flatness : hint_range(0.1, 1.0) = 0.5;
// Ruído sem emenda que a rasga em fiapos conforme envelhece, e quantas voltas dele cabem num raio.
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform float wisp_scale = 0.35;
// Distância da câmera ao meio dela, em raios: some de near_fade.x para dentro, inteira de .y em
// diante. Ninguém a vê de dentro.
uniform vec2 near_fade = vec2(1.1, 2.4);
// Teto de cada lâmpada (o canal mais forte): a do próprio estouro nasce encostada na poeira.
uniform float most_lamp = 0.6;
// Quanto da luz ambiente, azul, ela pega.
uniform float sky_light_share : hint_range(0.0, 1.0) = 0.6;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

varying flat vec3 middle;
varying flat float radius;
varying flat float seed;
varying flat float life;
varying flat float strength;


void vertex() {
	float away;
	float forward;

	middle = MODEL_MATRIX[3].xyz;
	radius = 0.5 * length(MODEL_MATRIX[0].xyz);
	away = distance(middle, CAMERA_POSITION_WORLD) / max(radius, 0.001);
	seed = INSTANCE_CUSTOM.x * 5.0;
	life = INSTANCE_CUSTOM.y;
	strength = COLOR.a * smoothstep(near_fade.x, near_fade.y, away)
			* (1.0 - 0.6 * smoothstep(0.3, 1.0, life));
	// O cartão vem para a frente da bola sem mudar de tamanho na tela: o piso, que a corta ao meio,
	// não corta o cartão.
	forward = max(1.0 - 1.0 / max(away, 1.0), 0.01);
	// O quad tem lado 1. Apagado, encolhe a zero: custo zero de preenchimento.
	VERTEX *= strength > 0.001 ? 2.0 * radius : 0.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = mat4(vec4(MODELVIEW_MATRIX[0].xyz * forward, 0.0),
			vec4(MODELVIEW_MATRIX[1].xyz * forward, 0.0),
			vec4(MODELVIEW_MATRIX[2].xyz * forward, 0.0),
			vec4(MODELVIEW_MATRIX[3].xyz * forward, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	// A bola vira uma esfera de raio 1 no meio do mundo; a vista entra e sai dela.
	vec3 size = radius * vec3(1.0, flatness, 1.0);
	vec3 from = (CAMERA_POSITION_WORLD - middle) / size;
	vec3 along = normalize(mat3(INV_VIEW_MATRIX) * VERTEX) / size;
	float stretch = dot(along, along);
	float toward = dot(along, from);
	float inside = toward * toward - stretch * (dot(from, from) - 1.0);

	if (inside <= 0.0) {
		discard;
	}

	float half_way = sqrt(inside) / stretch;
	float nearest = -toward / stretch;
	// 1 no meio dela, 0 na beira.
	float heart = inside / stretch;
	vec4 scene = INV_PROJECTION_MATRIX
			* vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	float stopped_at = length(scene.xyz / scene.w);
	float seen = clamp((stopped_at - nearest + half_way) / (2.0 * half_way), 0.0, 1.0);
	vec3 within = from + along * nearest;
	float wisps = texture(noise_texture, vec2(within.x + within.z * 0.6, within.y + life * 0.7)
			* wisp_scale + vec2(seed, seed * 0.37)).r;
	float torn = smoothstep(0.15 + 0.35 * life, 0.75 + 0.2 * life, wisps + 0.25 * heart);
	float cover = density * strength * heart * heart * smoothstep(0.0, 1.0, seen) * torn;

	if (cover <= 0.002) {
		discard;
	}

	ALBEDO = pale;
	AO = sky_light_share;
	NORMAL = normalize(mat3(VIEW_MATRIX)
			* ((from + along * (nearest - half_way)) / vec3(1.0, flatness, 1.0)));
	ALPHA = cover;
}


void light() {
	vec3 reaching = LIGHT_COLOR * ATTENUATION / PI;
	float brightest = max(max(reaching.r, reaching.g), max(reaching.b, 0.001));

	if (!LIGHT_IS_DIRECTIONAL) {
		reaching *= min(most_lamp / brightest, 1.0);
	}

	DIFFUSE_LIGHT += reaching * mix(0.35, 1.0, dot(NORMAL, LIGHT) * 0.5 + 0.5);
}
