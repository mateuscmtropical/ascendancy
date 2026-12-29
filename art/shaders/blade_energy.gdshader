shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

// O azul do cavaleiro renegado: poder que corre pela espada e pelas fendas da armadura, não tinta. Na espada vale para
// os dois fios e o desenho do miolo (tools_src/boss_knight_sword.py); na armadura, para as fendas entre as placas, a
// viseira e as escamas (boss_knight_shapes.py). UV.x = ao longo da peça, do cabo (0) à ponta (1) na lâmina e dos pés
// para a cabeça, a partir de 1, na armadura; UV.y = largura do fio, da raiz (0) à borda (1), +2 no fio fraco e, sem
// fio, abaixo de -0,5 (o desenho e a armadura inteira, onde ela diz também a volta do corpo). O brilho corre em ondas,
// a raiz do fio se mistura ao aço e a borda ondula e se desfaz (recorte, no passe opaco). As línguas que se soltam são
// flame_ribbon.gdshader (PowerWisps).

#include "res://art/shaders/black_wound.gdshaderinc"

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D heat_ramp : repeat_disable, source_color;
uniform float energy = 1.7;
uniform float flow_speed = 0.55;
uniform float ripple_reach = 0.007;
uniform float dim_side = 0.62;
// 0 a 1: guardada, na mão, no golpe, em fúria (PowerWisps.power).
instance uniform float power = 0.5;
// 0 a 1: quanto o dono dela já sumiu ao morrer (PowerWisps.gone); o ruído a rói até não sobrar nada.
instance uniform float gone = 0.0;

varying float across;
varying float is_drawing;
varying float side_strength;


void vertex() {
	float is_dim = step(1.5, UV.y);

	is_drawing = step(UV.y, -0.5);
	side_strength = mix(1.0, dim_side, is_dim);
	across = max(UV.y - 2.0 * is_dim, 0.0);

	float wave = sin(UV.x * 46.0 - TIME * 8.0) + 0.6 * sin(UV.x * 97.0 - TIME * 13.0 + is_dim * 2.0);

	VERTEX.x += sign(VERTEX.x) * across * wave * ripple_reach * (0.35 + power);
	wound_place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = wound_part(VERTEX, MODEL_MATRIX, wound_place);
}


void fragment() {
	if (wound_kind != 0 && wound_away(wound_place) < 0.0) {
		discard;
	}

	// na armadura cada fenda é pequena: o ruído aperta e estica em fios, para o brilho se ver correr dentro dela
	float is_armor = step(1.0001, UV.x);
	float tight = mix(1.0, 2.6, is_armor);
	float run = TIME * flow_speed * (0.7 + 0.6 * power) * mix(1.0, 1.7, is_armor);
	float side = side_strength * 3.1 + is_drawing * UV.y * mix(1.3, 13.0, is_armor);
	float coarse = texture(noise_texture, vec2(side + across * 0.12, UV.x * 1.3 * tight - run)).r;
	float fine = texture(noise_texture, vec2(side + across * 0.35 + 0.3, UV.x * 4.1 * tight - run * 2.3)).r;
	float wave = 0.5 + 0.5 * sin(UV.x * 15.0 - TIME * 4.2 + coarse * 5.0);
	float ragged = (fine - 0.5) * 1.5 + (coarse - 0.5) * 0.7;
	float heat = 0.16 + 0.42 * power + (coarse - 0.5) * 0.9 + 0.32 * wave * wave * (0.5 + power);

	heat += is_armor * ((fine - 0.5) * 0.75 + 0.10);
	// mais forte nas asas em V, onde o poder nasce
	heat += 0.22 * smoothstep(0.35, 0.0, UV.x);
	// a raiz do fio entra no aço sem linha reta
	heat *= mix(smoothstep(-0.05, 0.5, across + ragged * 0.5), 1.0, is_drawing);
	heat = clamp(heat, 0.0, 1.0);

	// de lado a superfície escurece: escamas vizinhas não viram uma mancha só
	float facing = mix(1.0, mix(0.35, 1.0, abs(dot(NORMAL, VIEW))), is_drawing);

	ALBEDO = texture(heat_ramp, vec2(heat, 0.5)).rgb * energy * side_strength * facing;
	ALPHA = is_drawing > 0.5 ? 1.0 : step(across, 0.80 + ragged * 0.6);
	ALPHA *= step(gone * 1.01, coarse);
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	vec2 wound = wound_edge(wound_place, true, false, TIME);

	ALBEDO = ALBEDO * wound.x + vec3(0.86, 0.83, 1.0) * 3.6 * wound.y;
}
