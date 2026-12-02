shader_type canvas_item;
render_mode unshaded;
// O mundo fecha em volta de quem desenha o corte (CleaveDrawing): as bordas da tela borram para o
// meio com franja de cor, perdem a cor e escurecem; o meio fica limpo. strength de 0 a 1.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// Distância do meio (alturas de tela) em que o aperto começa e em que fica inteiro.
uniform float clear_radius = 0.3;
uniform float closed_radius = 0.95;
uniform float blur_reach = 0.14;
uniform float darkness : hint_range(0.0, 1.0) = 0.78;
uniform vec3 cold_tint = vec3(0.62, 0.74, 1.0);

const int SAMPLES = 9;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 away = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(clear_radius, closed_radius, length(away * vec2(aspect, 1.0))) * strength;
	vec3 scene = vec3(0.0);
	vec3 weights = vec3(0.0);

	// Cada cor pesa mais num trecho do borrão: a franja sai sem leituras a mais.
	for (int index = 0; index < SAMPLES; index++) {
		float share = float(index) / float(SAMPLES - 1);
		vec3 weight = vec3(1.0 - share * 0.8, 1.0 - abs(share - 0.5), 0.2 + share * 0.8);

		scene += texture(screen_texture, SCREEN_UV - away * share * edge * blur_reach).rgb * weight;
		weights += weight;
	}

	scene /= weights;
	scene = mix(scene, cold_tint * dot(scene, LUMA), edge * 0.7);
	COLOR = vec4(scene * (1.0 - edge * darkness), 1.0);
}
