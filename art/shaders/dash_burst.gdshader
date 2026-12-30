shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The air that closes where he stood when the dash kicks off (DashTrail): a thin ring that opens
// across the way of the dash and tears apart.

uniform vec3 tint : source_color = vec3(0.72, 0.9, 1.0);
// 0 = just kicked, 1 = gone.
instance uniform float age = 1.0;


void fragment() {
	vec2 spot = UV * 2.0 - 1.0;
	float far = length(spot);
	float turn = atan(spot.y, spot.x);
	float opened = 1.0 - (1.0 - age) * (1.0 - age);
	float radius = mix(0.2, 0.9, opened);
	float torn = 0.55 + 0.45 * sin(turn * 5.0 + 1.3) * sin(turn * 11.0 + age * 5.0);
	float thick = mix(0.16, 0.035, opened) * (0.5 + torn);
	float ring = exp(-pow((far - radius) / thick, 2.0));

	ALBEDO = tint;
	ALPHA = ring * torn * (1.0 - age) * (1.0 - age) * 0.85 * (1.0 - smoothstep(0.92, 1.0, far));
}
