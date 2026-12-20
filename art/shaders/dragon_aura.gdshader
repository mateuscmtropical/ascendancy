shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "dragon_path.gdshaderinc"

// Os rastros de luz que giram em volta do dragão de energia: fitas em espiral (peça Aura) acesas em
// pedaços que correm para o rabo, finas e mais fortes no meio.

uniform vec3 light_color : source_color = vec3(1.0, 0.8, 0.32);
uniform float light_energy = 2.6;
uniform float most_alpha = 1.0;
uniform float run_speed = 16.0;

varying vec3 body_place;


void vertex() {
	float wave = TIME * 4.0 + (piece_start - VERTEX.z) * 0.35 + UV.y * 3.0;

	body_place = vec3(VERTEX.xy, piece_start - VERTEX.z);
	VERTEX.xy *= 1.0 + 0.12 * sin(wave);
	bend_along_path(UV2.x + piece_start, VERTEX, NORMAL, TANGENT);
}


void fragment() {
	float left = metres_to_burn(body_place.z, body_place);
	float along = body_place.z - TIME * run_speed;
	float streak = smoothstep(0.32, 0.62, ember_noise(vec3(along * 0.07, UV.y * 7.0, 0.0)));
	// Com MSAA a UV passa da beirada: negativo em pow vira NaN, e o glow espalhava em branco.
	float across = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);

	if (left < 0.0) {
		discard;
	}

	ALBEDO = light_color * light_energy;
	ALPHA = streak * pow(across, 1.6) * most_alpha;
}
