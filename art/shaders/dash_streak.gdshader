shader_type spatial;
// Risco fino de vento do dash: afilado em agulha nas duas pontas (UV.x) e com queda gaussiana
// suave nas bordas superior/inferior (UV.y) — elimina completamente qualquer barra retangular.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 core_color : source_color = vec3(0.86, 0.97, 1.0);
uniform vec3 edge_color : source_color = vec3(0.24, 0.64, 0.96);

void fragment() {
	// UV.x: 0 = cauda antiga, 1 = ponta junto ao herói; UV.y: 0..1 transversal.
	float across = pow(sin(clamp(UV.y, 0.0, 1.0) * 3.14159265), 2.4);
	float tail_fade = smoothstep(0.0, 0.52, UV.x);
	float head_fade = smoothstep(1.0, 0.82, UV.x);
	float shape = across * tail_fade * head_fade;
	float hot = pow(across, 2.0) * smoothstep(0.35, 0.85, UV.x);

	ALBEDO = mix(edge_color, core_color, hot);
	ALPHA = clamp(shape * COLOR.a, 0.0, 1.0);
}
