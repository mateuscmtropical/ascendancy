shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The breath of the kick on the floor (DashTrail): a thin low wave that runs out from under his feet
// and thins away, uneven but whole: torn in pieces it read as petals.

uniform vec3 tint : source_color = vec3(0.72, 0.9, 1.0);
// 0 = just kicked, 1 = gone.
instance uniform float age = 1.0;


void fragment() {
	vec2 spot = UV * 2.0 - 1.0;
	float far = length(spot);
	float turn = atan(spot.x, spot.y);
	float opened = 1.0 - (1.0 - age) * (1.0 - age);
	float radius = mix(0.2, 0.9, opened);
	// whole turns only, so that the circle closes
	float torn = 0.7 + 0.17 * sin(turn * 3.0 + 1.0) + 0.13 * sin(turn * 7.0 + 2.6 + age * 2.0);
	float thick = mix(0.12, 0.03, opened) * (0.6 + 0.6 * torn);
	float ring = exp(-pow((far - radius) / thick, 2.0));

	ALBEDO = tint;
	ALPHA = ring * torn * (1.0 - age) * (1.0 - age) * 0.24 * (1.0 - smoothstep(0.92, 1.0, far));
}
