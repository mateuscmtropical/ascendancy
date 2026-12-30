shader_type spatial;

// Vitral da Agulha de Spirewick (tools_src/spire_tower.py): a cor da vidraça e a hora em que ela
// acende vêm do vértice. COLOR.r é a ordem na subida (0 a primeira, 1 o Pavio na ponta), COLOR.g o
// matiz, COLOR.b 1 no Pavio. O material tem lit_share: tudo o que vem antes dela na ordem está
// aceso (features/town/spire_lights.gd). De dia é vidro escuro com chumbo.

uniform float lit_share : hint_range(0.0, 1.1) = 0.0;
uniform float energy : hint_range(0.0, 8.0) = 2.6;
uniform float wick_energy : hint_range(0.0, 16.0) = 7.0;
uniform vec3 candle_color : source_color = vec3(1.0, 0.66, 0.3);
uniform vec3 lead_color : source_color = vec3(0.16, 0.15, 0.18);


vec3 hue_of(float share) {
	vec3 wheel = 0.5 + 0.5 * cos(6.28318 * (share + vec3(0.0, 0.36, 0.62)));

	return mix(vec3(0.95, 0.62, 0.22), wheel, 0.62);
}


void fragment() {
	bool is_wick = COLOR.b > 0.9;
	vec2 pane = UV * (is_wick ? vec2(1.0, 5.0) : vec2(3.0, 5.0));
	vec2 cell = floor(pane);
	vec2 inside = abs(fract(pane) - 0.5);
	float near = clamp(1.0 - length(fwidth(pane)) * 1.6, 0.0, 1.0);
	float lead = smoothstep(0.44, 0.47, max(inside.x, inside.y)) * near;
	/* A chama no meio da vidraça, em âmbar, sobre o matiz de cada uma. */
	float flame = 1.0 - smoothstep(0.16, 0.2, abs(UV.x - 0.5) + 0.5 * abs(UV.y - 0.56));
	float dice = fract(sin(dot(cell + COLOR.g * 40.0, vec2(12.99, 78.2))) * 43758.5);
	vec3 glass = hue_of(COLOR.g + dice * 0.13) * mix(0.7, 1.15, dice);
	float is_lit = smoothstep(0.0, 0.004, lit_share - COLOR.r);
	float flicker = 0.92 + 0.08 * sin(TIME * (1.1 + dice) + COLOR.r * 90.0);

	glass = mix(glass, vec3(1.0, 0.78, 0.36), flame * 0.9);
	glass = is_wick ? mix(vec3(1.0, 0.5, 0.16), vec3(1.0, 0.86, 0.5), UV.y) : glass;
	ALBEDO = mix(glass * (is_wick ? 0.55 : 0.22), lead_color, lead);
	ROUGHNESS = mix(0.12, 0.6, lead);
	METALLIC = 0.1;
	EMISSION = glass * candle_color * (is_wick ? wick_energy : energy) * is_lit * flicker * (1.0 - lead);
}
