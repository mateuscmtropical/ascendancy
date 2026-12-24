shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Coluna de luz da lasca da corrente (RoadSplinter): forte no pé, some no céu e nas bordas, com
// fios de luz que sobem devagar.

uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.38);
uniform float strength = 0.9;


void fragment() {
	float up = 1.0 - UV.y;
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float threads = 0.75 + 0.25 * sin(UV.x * 50.0 + TIME * 0.6) * sin(up * 26.0 - TIME * 1.7);

	ALBEDO = tint * strength * edge * threads * pow(1.0 - up, 1.6);
	ALPHA = 1.0;
}
