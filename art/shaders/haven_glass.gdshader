shader_type spatial;

// Vidro colorido de Glasshaven (boias, frascos, vitrais, globo do chafariz): a cor vem do vértice.
// De dia deixa passar um pouco da própria cor na borda; de noite acende com night_glow, como as
// janelas (window_glass.gdshader).

global uniform float night_glow;

uniform float rim_strength : hint_range(0.0, 2.0) = 0.55;
uniform float night_energy : hint_range(0.0, 6.0) = 0.85;


void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);

	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	EMISSION = COLOR.rgb * (rim * rim_strength + night_glow * night_energy);
}
