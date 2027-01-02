shader_type spatial;
// Cristal em cima da cabeça (KarmaCrystal): gira e flutua aqui, sem script por quadro. As faces
// pegam um claro fixo de cima e uma borda que acende no contorno, para ler como pedra lapidada em
// qualquer luz; sem luz da cena, para a cor do carma valer igual na sombra e ao sol. A cor e a fase
// vêm por instância (um material só para todos); travado (marked) cresce, gira rápido e a borda
// fica branca pulsando.
render_mode unshaded, shadows_disabled, cull_disabled;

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
uniform vec4 marked_rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void vertex() {
	float angle = phase + TIME * mix(spin_speed, marked_spin_speed, marked);
	mat3 spin = mat3(
		vec3(cos(angle), 0.0, -sin(angle)), vec3(0.0, 1.0, 0.0), vec3(sin(angle), 0.0, cos(angle))
	);

	VERTEX = spin * VERTEX * mix(1.0, marked_scale, marked);
	VERTEX.y += bob_height * sin(TIME * bob_speed + phase);
	VERTEX *= smoothstep(gone_at, whole_at, length((MODELVIEW_MATRIX * vec4(vec3(0.0), 1.0)).xyz));
	NORMAL = spin * NORMAL;
}

void fragment() {
	vec3 light_dir = normalize((VIEW_MATRIX * vec4(0.3, 0.8, 0.5, 0.0)).xyz);
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	float facet = 0.55 + 0.45 * max(dot(normal, light_dir), 0.0);
	float rim = pow(1.0 - abs(dot(normal, VIEW)), 3.0);
	float pulse = 0.6 + 0.4 * sin(TIME * 6.0);
	vec3 rim_color = mix(crystal_color.rgb * 1.6 + 0.15, marked_rim_color.rgb * pulse, marked);

	ALBEDO = crystal_color.rgb * facet + rim_color * rim;
}
