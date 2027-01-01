shader_type spatial;
// Contorno do cristal do alvo travado (KarmaCrystal, segunda passada do material): a mesma pedra
// maior, só as faces de trás, numa cor chapada; atrás do cristal sobra uma borda grossa em volta
// dele (contorno de casca invertida, como o realce do alvo em MMOs e jogos de ação). Sem trava
// (marked = 0) a casca some (escala zero). Gira e flutua junto com o cristal.
render_mode unshaded, shadows_disabled, cull_front;

// os mesmos parâmetros por instância do cristal, na mesma ordem (o Godot liga um índice por nome)
instance uniform vec4 crystal_color : source_color = vec4(0.25, 0.95, 0.35, 1.0);
instance uniform float marked = 0.0;
instance uniform float phase = 0.0;
uniform float spin_speed = 1.2;
uniform float marked_spin_speed = 4.0;
uniform float marked_scale = 1.4;
uniform float bob_height = 0.03;
uniform float bob_speed = 2.0;
// De perto da câmera (m) encolhe até sumir: com o herói encostado na parede ele tomava a tela.
uniform float gone_at = 0.9;
uniform float whole_at = 2.4;
uniform float outline_grow = 1.32;
uniform vec4 outline_color : source_color = vec4(1.0, 0.92, 0.45, 1.0);

void vertex() {
	float angle = phase + TIME * mix(spin_speed, marked_spin_speed, marked);
	mat3 spin = mat3(
		vec3(cos(angle), 0.0, -sin(angle)), vec3(0.0, 1.0, 0.0), vec3(sin(angle), 0.0, cos(angle))
	);

	VERTEX = spin * VERTEX * mix(0.0, marked_scale * outline_grow, marked);
	VERTEX.y += bob_height * sin(TIME * bob_speed + phase);
	VERTEX *= smoothstep(gone_at, whole_at, length((MODELVIEW_MATRIX * vec4(vec3(0.0), 1.0)).xyz));
}

void fragment() {
	float pulse = 0.75 + 0.25 * sin(TIME * 6.0);

	ALBEDO = outline_color.rgb * pulse;
}
