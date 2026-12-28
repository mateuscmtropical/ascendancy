shader_type spatial;
// O clarão no corpo do herói quando a luz (o orbe, a arma viva) o acerta (ShotContact): só soma, na
// cor de quem bateu e mais no contorno. O branco que cobria o corpo todo o deixava um boneco de
// gesso, e com quatro golpes seguidos era só o que se via.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.4, 0.68, 1.0);
// Nomes próprios: o material é o mesmo do branco, que tem o véu e o contorno dele.
uniform float glow_all = 0.05;
uniform float glow_rim = 0.75;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);

	ALBEDO = mix(tint, vec3(1.0), 0.25) * (glow_all + glow_rim * pow(1.0 - facing, 2.2));
}
