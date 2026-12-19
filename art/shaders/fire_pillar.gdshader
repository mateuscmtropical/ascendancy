shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Pilar de fogo da explosão lendária num cilindro aberto (altura 1, raio 1, a escala dá o tamanho):
// línguas de fogo subindo depressa por um ruído que corre para cima, miolo quase branco onde o
// cilindro é visto de frente e borda alaranjada; a base é a parte mais quente. strength acende e
// apaga o pilar todo. cover é quanto ele tapa o que está atrás: 0 só soma luz (contra o céu azul o
// laranja vira rosa), mais perto de 1 a cor dele é a que se vê.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 edge_color : source_color = vec3(1.0, 0.22, 0.04);
uniform vec3 core_color : source_color = vec3(1.0, 0.9, 0.7);
uniform float energy = 7.0;
uniform float climb_speed = 1.6;
uniform float cover : hint_range(0.0, 1.0) = 0.0;
instance uniform float strength = 1.0;

varying float height;

void vertex() {
	height = VERTEX.y + 0.5;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float tongues = texture(noise_texture, vec2(UV.x * 3.0, height * 1.2 - TIME * climb_speed)).r;
	float fine = texture(noise_texture, vec2(UV.x * 7.0 + 0.3, height * 3.0 - TIME * climb_speed * 1.7)).r;
	float flame = clamp(tongues * 0.65 + fine * 0.5 - height * 0.35, 0.0, 1.0);
	float core = pow(facing, 2.5);
	float top_fade = 1.0 - smoothstep(0.75, 1.0, height);

	float light = flame * flame * (0.4 + core) * energy * strength * top_fade;

	ALBEDO = mix(edge_color, core_color, core * flame) * light;
	ALPHA = clamp(light, 0.0, 1.0) * cover;
}
