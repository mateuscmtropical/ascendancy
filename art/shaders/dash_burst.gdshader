shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The breath of the kick on the floor (DashTrail): a thin low wave that runs out from under his feet
// and tears apart in wisps.

uniform vec3 tint : source_color = vec3(0.72, 0.9, 1.0);
// 0 = just kicked, 1 = gone.
instance uniform float age = 1.0;


float grain(float at) {
	float cell = floor(at);
	float part = smoothstep(0.0, 1.0, fract(at));

	return mix(fract(sin(cell * 127.1) * 43758.5453), fract(sin((cell + 1.0) * 127.1) * 43758.5453), part);
}


void fragment() {
	vec2 spot = UV * 2.0 - 1.0;
	float far = length(spot);
	float turn = atan(spot.x, spot.y);
	float opened = 1.0 - (1.0 - age) * (1.0 - age);
	float radius = mix(0.2, 0.9, opened);
	// long wisps and short ones; the seam of the turn falls ahead of him, where the wave is weakest
	float torn = smoothstep(0.25 + 0.5 * age, 0.95, grain((turn + 3.1416) * 2.2) * 0.65 + grain((turn + 3.1416) * 7.0 + 9.0) * 0.45);
	float thick = mix(0.12, 0.03, opened) * (0.6 + 0.6 * torn);
	float ring = exp(-pow((far - radius) / thick, 2.0));

	ALBEDO = tint;
	ALPHA = ring * torn * (1.0 - age) * (1.0 - age) * 0.32 * (1.0 - smoothstep(0.92, 1.0, far));
}
