shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// O risco da arma da armadura viva (SoulEdge): uma lua de fogo frio. UV.x anda do ponto mais velho
// (0) ao mais novo (1), UV.y do lado de dentro (0) ao fio (1), e COLOR.a é o quanto cada pedaço
// ainda está fresco. O fio é uma linha acesa; para dentro ficam fiapos corridos no sentido do
// corte, que o ruído rói à medida que envelhecem.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.4, 0.68, 1.0);
uniform vec3 deep : source_color = vec3(0.06, 0.16, 0.7);
uniform float energy = 2.0;

void fragment() {
	// Presos entre 0 e 1: um fio abaixo de zero, o pow devolvia um ponto que não é número e o brilho
	// da tela o abria numa bola branca.
	float across = clamp(UV.y, 0.001, 1.0);
	float fresh = clamp(COLOR.a, 0.0, 1.0);
	float threads = texture(noise_texture, vec2(UV.x * 0.5 - TIME * 0.7, across * 1.6)).r;
	float fine = texture(noise_texture, vec2(UV.x * 0.8 - TIME * 1.1, across * 6.0 + 0.3)).r;
	float line = smoothstep(0.80, 0.93, across) * smoothstep(1.0, 0.955, across);
	float body = pow(across, 1.7) * smoothstep(1.0, 0.93, across);
	float torn = smoothstep(0.0, 0.32, fresh * 1.5 - threads * 0.75 - (1.0 - across) * 0.45);
	float strands = smoothstep(0.42, 0.72, fine);
	vec3 light = deep * body * (0.5 + threads) + tint * strands * body * 0.55
		+ mix(tint, vec3(1.0), 0.45 * fresh) * line * (0.35 + fresh);

	ALBEDO = light * torn * energy * smoothstep(0.0, 0.2, UV.x)
		* mix(1.0, line, smoothstep(0.86, 1.0, UV.x));
}
