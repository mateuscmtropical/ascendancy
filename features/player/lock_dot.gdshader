shader_type spatial;
// The lock-on dot (LockDot): a plain white disc, always facing the camera, always the same size on
// screen and drawn over everything.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Diameter of the dot, as a share of the screen height. The owner (15/12): the dot was too big and
// the dark ring around it should go. The white disc was ~0.017 inside the ring; 0.014 (~15 px at
// 1080p) is Claude's number, the owner did not choose it.
uniform float screen_share = 0.014;

void vertex() {
	vec4 center = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	// PROJECTION_MATRIX[1][1] is 1 / tan(half the vertical field of view).
	float world_size = screen_share * 2.0 * -center.z / PROJECTION_MATRIX[1][1];

	POSITION = PROJECTION_MATRIX * (center + vec4(VERTEX.xy * world_size, 0.0, 0.0));
}

void fragment() {
	float radius = length(UV - 0.5) * 2.0;

	ALBEDO = vec3(1.0);
	ALPHA = 1.0 - smoothstep(0.8, 1.0, radius);
}
