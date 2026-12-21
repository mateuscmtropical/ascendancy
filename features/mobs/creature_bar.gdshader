shader_type spatial;
// Barra de vida em cima do bicho: um quadrado virado para a câmera, cheio até fill (por instância:
// o material é um só para todos). A cor da vida vem por instância (CreatureBody.health_color:
// verde, amarela ao descer, vermelha nos últimos 20%). O alvo travado aparece no cristal do carma
// (KarmaCrystal), não aqui. Por cima de tudo, sem luz.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

instance uniform float fill = 1.0;
instance uniform vec4 fill_color : source_color = vec4(0.42, 0.8, 0.22, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.04, 0.06, 0.75);
uniform float border = 0.06;
// Mais perto da câmera que isto (m) a barra encolhe para não crescer na tela.
uniform float full_size_from = 4.0;
// A barra não passa deste ponto da tela (0 no meio, 1 na borda de cima): a do bicho alto, que de
// perto fica acima do quadro, para na borda em vez de sumir.
uniform float highest_on_screen = 0.95;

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
	float inner_x = (UV.x - border * 0.25) / (1.0 - border * 0.5);
	bool is_inside = UV.y > border && UV.y < 1.0 - border;
	bool is_filled = is_inside && inner_x > 0.0 && inner_x < fill;
	vec4 bar = is_filled ? fill_color : back_color;

	ALBEDO = bar.rgb;
	ALPHA = bar.a;
}
