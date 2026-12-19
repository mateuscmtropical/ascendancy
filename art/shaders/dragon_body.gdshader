shader_type spatial;
render_mode cull_disabled;

#include "dragon_path.gdshaderinc"

// Corpo do dragão da magia. PROVISÓRIO: o tubo é pintado aqui pelo UV (x: 0 nas costas, 1 no meio da
// barriga, 2 na crista, 3 dentro da boca), em ouro de dois tons com a barriga em placas largas; o modelo de verdade
// traz a textura dele e fica só a dobra, as faixas de luz e o jeito de se desfazer.

uniform vec3 back_color : source_color = vec3(0.97, 0.78, 0.26);
uniform vec3 side_color : source_color = vec3(0.8, 0.48, 0.11);
uniform vec3 belly_color : source_color = vec3(0.74, 0.4, 0.13);
uniform vec3 plate_line_color : source_color = vec3(0.3, 0.13, 0.05);
uniform vec3 crest_color : source_color = vec3(0.62, 0.25, 0.07);
uniform vec3 mouth_color : source_color = vec3(0.45, 0.04, 0.03);
// Onde as costas viram lado e o lado vira barriga (no UV.x).
uniform vec2 tone_edges = vec2(0.4, 0.68);
uniform float plate_metres = 2.2;
uniform float glow_energy = 0.22;
uniform vec3 rim_color : source_color = vec3(1.0, 0.8, 0.35);
uniform float rim_energy = 0.9;
uniform vec3 ember_color : source_color = vec3(1.0, 0.42, 0.08);
uniform float ember_energy = 7.0;
uniform float ember_metres = 3.0;

varying float from_snout;
varying vec3 body_place;


vec3 body_paint(float around) {
	float plate = abs(fract(from_snout / plate_metres) - 0.5) * 2.0;
	float line = smoothstep(0.9, 0.96, plate);
	float edge = 1.0 - smoothstep(0.0, 0.03, abs(around - tone_edges.y));
	vec3 belly = mix(belly_color, back_color, smoothstep(0.35, 0.0, plate) * 0.35);
	vec3 paint = mix(back_color, side_color, step(tone_edges.x, around));

	paint = mix(paint, mix(belly, plate_line_color, line), step(tone_edges.y, around));
	paint = mix(paint, plate_line_color, edge);

	paint = mix(paint, crest_color, step(1.5, around));

	return mix(paint, mouth_color, step(2.5, around));
}


float soft_bands(float lit) {
	return smoothstep(0.3, 0.42, lit) * 0.55 + smoothstep(0.6, 0.74, lit) * 0.45;
}


void vertex() {
	from_snout = UV2.x + piece_start;
	body_place = vec3(VERTEX.xy, from_snout);
	open_jaw(1.0 - COLOR.r, VERTEX, NORMAL, TANGENT);
	bend_along_path(from_snout, VERTEX, NORMAL, TANGENT);
}


void fragment() {
	float left = metres_to_burn(from_snout, body_place);
	float ember = 1.0 - smoothstep(0.0, ember_metres, left);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 paint = body_paint(UV.x);

	if (left < 0.0) {
		discard;
	}

	ALBEDO = paint;
	ROUGHNESS = 0.5;
	EMISSION = paint * glow_energy + rim_color * rim * rim_energy * 0.5
			+ ember_color * ember * ember_energy;
}


void light() {
	float lit = dot(NORMAL, LIGHT) * 0.5 + 0.5;

	DIFFUSE_LIGHT += soft_bands(lit) * ATTENUATION * LIGHT_COLOR / PI;
}
