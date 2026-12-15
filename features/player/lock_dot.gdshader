shader_type spatial;
// The lock-on dot (LockDot): a white disc in a dark ring, always facing the camera, always the
// same size on screen and drawn over everything, so it reads on snow, grass and night alike.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Diameter of the whole dot (ring included), as a share of the screen height. 0.026 read as a
// speck on the review sheets and the ring was lost on a white cow (13/12): 0.032 and a darker
// ring are Claude's numbers, the owner did not choose them.
uniform float screen_share = 0.032;

void vertex() {
	vec4 center = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	// PROJECTION_MATRIX[1][1] is 1 / tan(half the vertical field of view).
	float world_size = screen_share * 2.0 * -center.z / PROJECTION_MATRIX[1][1];

	POSITION = PROJECTION_MATRIX * (center + vec4(VERTEX.xy * world_size, 0.0, 0.0));
}

void fragment() {
	float radius = length(UV - 0.5) * 2.0;
	float disc = 1.0 - smoothstep(0.5, 0.58, radius);
	float ring = 1.0 - smoothstep(0.88, 1.0, radius);

	ALBEDO = vec3(disc);
	ALPHA = max(disc, ring * 0.9);
}
