shader_type spatial;
// Barra de vida em cima do bicho: um quadrado virado para a câmera, cheio até fill (por instância,
// o material é um só para todos), com borda escura. Por cima de tudo, sem luz.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

instance uniform float fill = 1.0;
uniform vec4 fill_color : source_color = vec4(0.86, 0.16, 0.14, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.04, 0.06, 0.75);
uniform float border = 0.06;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]
	);
}

void fragment() {
	float inner_x = (UV.x - border * 0.25) / (1.0 - border * 0.5);
	bool is_inside = UV.y > border && UV.y < 1.0 - border;
	bool is_filled = is_inside && inner_x > 0.0 && inner_x < fill;

	ALBEDO = is_filled ? fill_color.rgb : back_color.rgb;
	ALPHA = is_filled ? fill_color.a : back_color.a;
}
