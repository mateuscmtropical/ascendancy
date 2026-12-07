shader_type spatial;
// Barra de vida em cima do bicho: um quadrado virado para a câmera, com a barra embaixo (cheia até
// fill, por instância: o material é um só para todos) e um triângulo apontando para baixo em cima.
// A cor da vida vem por instância (CreatureBody.health_color: verde, amarela ao descer, vermelha
// nos últimos 20%). O triângulo do alvo travado (marked) fica dourado e pulsa. Por cima de tudo,
// sem luz.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

instance uniform float fill = 1.0;
instance uniform float marked = 0.0;
instance uniform vec4 fill_color : source_color = vec4(0.42, 0.8, 0.22, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.04, 0.06, 0.75);
uniform vec4 triangle_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform vec4 marked_color : source_color = vec4(1.0, 0.82, 0.3, 1.0);
// Parte de cima do quadrado que é do triângulo (o resto é a barra) e a folga entre os dois.
uniform float triangle_share = 0.6;
uniform float gap_share = 0.12;
// Meia largura do triângulo em partes da largura da barra.
uniform float triangle_half_width = 0.07;
uniform float border = 0.06;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]
	);
}

void fragment() {
	float bar_y = (UV.y - triangle_share) / (1.0 - triangle_share);
	float triangle_y = UV.y / (triangle_share - gap_share);
	float pulse = 0.75 + 0.25 * sin(TIME * 6.0);
	bool is_bar = bar_y >= 0.0;
	bool is_triangle = triangle_y <= 1.0
		&& abs(UV.x - 0.5) < triangle_half_width * (1.0 - triangle_y);
	float inner_x = (UV.x - border * 0.25) / (1.0 - border * 0.5);
	bool is_inside = bar_y > border && bar_y < 1.0 - border;
	bool is_filled = is_inside && inner_x > 0.0 && inner_x < fill;
	vec4 bar = is_filled ? fill_color : back_color;
	vec4 mark = marked > 0.5 ? vec4(marked_color.rgb, marked_color.a * pulse) : triangle_color;

	if (!is_bar && !is_triangle) {
		discard;
	}

	ALBEDO = is_bar ? bar.rgb : mark.rgb;
	ALPHA = is_bar ? bar.a : mark.a;
}
