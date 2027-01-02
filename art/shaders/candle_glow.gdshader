shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// O claro das velas na parede em volta de um quadro (tools_src/gallery_frames.py): o vértice já traz quanto cai em cada
// ponto, e ele morre antes da beira da malha. Treme um pouco, cada quadro no seu tempo.

uniform vec3 warm : source_color = vec3(1.0, 0.56, 0.24);
uniform float strength = 0.16;

varying float flicker;


void vertex() {
	vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = floor((spot.x + spot.z) * 0.25) * 1.7;

	flicker = 0.93 + 0.045 * sin(TIME * 7.3 + phase) + 0.025 * sin(TIME * 17.9 + phase * 2.3);
}


void fragment() {
	ALBEDO = warm * COLOR.r * strength * flicker;
}
