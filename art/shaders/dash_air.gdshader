shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The air the dash cuts (DashTrail), one instance of a MultiMesh for each thread: it lies along the
// local z, opened toward the camera, a needle at both ends, brighter near the head.
// INSTANCE_CUSTOM: the second it was born (of now), the seconds it lives, its half width (m), light.

uniform float now = 0.0;
// What is left of the threads for who looks along them: from behind they would be drawn over him.
uniform float from_behind = 0.45;
uniform vec3 tint : source_color = vec3(0.78, 0.92, 1.0);

varying float light;


void vertex() {
	float share = clamp((now - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.001), 0.0, 1.0);
	vec3 along = MODEL_MATRIX[2].xyz;
	// the tail runs up to the head as it dies
	float place = mix(share * share, 1.0, UV.y) - 0.5;
	vec3 center = MODEL_MATRIX[3].xyz + along * place;
	vec3 across = normalize(cross(normalize(along), CAMERA_POSITION_WORLD - center));
	vec3 world = center + across * VERTEX.x * INSTANCE_CUSTOM.z;

	vec2 look = INV_VIEW_MATRIX[2].xz;
	float in_line = abs(dot(look, normalize(along.xz))) / max(length(look), 0.001);

	light = mix(1.0, from_behind, smoothstep(0.55, 0.85, in_line));
	light *= INSTANCE_CUSTOM.w * (1.0 - share) * step(0.0005, INSTANCE_CUSTOM.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}


void fragment() {
	float side = abs(UV.x * 2.0 - 1.0);
	float body = smoothstep(0.0, 0.7, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	float needle = max(1.0 - side / max(body, 0.001), 0.0);

	ALBEDO = tint;
	ALPHA = needle * needle * body * light;
}
