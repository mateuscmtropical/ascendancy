shader_type spatial;
// A vida do chefe de fases em cima dele (BossBody.stack_bar): a barra dos bichos
// (creature_bar.gdshader) em três linhas do mesmo tamanho, uma por fase. A de cima esvazia
// primeiro, e a que acabou fica como trilho vazio.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

instance uniform float fill = 1.0;
instance uniform vec4 fill_color : source_color = vec4(0.42, 0.8, 0.22, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.04, 0.06, 0.75);
// Parte da vida em que acaba a linha de cima e a do meio.
uniform vec2 cuts = vec2(0.7, 0.4);
// Moldura de cada linha e vão entre elas, em parte da altura de uma linha.
uniform float border = 0.12;
uniform float gap = 0.16;
// Mais perto da câmera que isto (m) a barra encolhe para não crescer na tela.
uniform float full_size_from = 4.0;
// A barra não passa deste ponto da tela (0 no meio, 1 na borda de cima).
uniform float highest_on_screen = 0.9;

void vertex() {
	vec4 center = VIEW_MATRIX * MODEL_MATRIX[3];
	float away = -center.z;

	VERTEX *= clamp(away / full_size_from, 0.0, 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]
	);

	if (away > 0.0) {
		float top = highest_on_screen * away / abs(PROJECTION_MATRIX[1][1]);

		MODELVIEW_MATRIX[3].y = min(center.y, top);
	}
}

void fragment() {
	float line = min(floor(UV.y * 3.0), 2.0);
	float in_line = (UV.y * 3.0 - line) / (1.0 - gap);
	float highest = line < 0.5 ? 1.0 : (line < 1.5 ? cuts.x : cuts.y);
	float lowest = line < 0.5 ? cuts.x : (line < 1.5 ? cuts.y : 0.0);
	float line_fill = clamp((fill - lowest) / (highest - lowest), 0.0, 1.0);
	float inner_x = (UV.x - border * 0.1) / (1.0 - border * 0.2);
	bool is_inside = in_line > border && in_line < 1.0 - border;
	bool is_filled = is_inside && inner_x > 0.0 && inner_x < line_fill;
	vec4 bar = is_filled ? fill_color : back_color;

	ALBEDO = bar.rgb;
	ALPHA = in_line > 1.0 ? 0.0 : bar.a;
}
