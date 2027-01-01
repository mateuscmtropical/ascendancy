shader_type spatial;

// Os globos dos postes da praça: vidro opalino apagado de dia; ao anoitecer acendem de dentro para
// fora, claros no miolo e mel na beira. night_glow vem de features/sky/day_night_cycle.gd.

global uniform float night_glow;

uniform vec3 glass_color : source_color = vec3(0.93, 0.91, 0.85);
uniform vec3 core_color : source_color = vec3(1.0, 0.9, 0.68);
uniform vec3 edge_color : source_color = vec3(1.0, 0.62, 0.27);
uniform float energy : hint_range(0.0, 6.0) = 2.2;


void fragment() {
	float middle = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);

	ALBEDO = glass_color * (1.0 - 0.6 * night_glow);
	ROUGHNESS = 0.25;
	EMISSION = mix(edge_color, core_color, middle) * mix(0.55, 1.0, middle) * energy * night_glow;
}
