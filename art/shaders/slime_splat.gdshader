shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The slime a glob leaves on the ground (SlimeSplat): a wet lobed stain with a raised edge that
// catches the light. It spreads at once, sits, and dries up inwards.

uniform vec3 tint : source_color = vec3(0.16, 0.6, 0.14);

instance uniform float age : hint_range(0.0, 1.0) = 0.0;
instance uniform float seed = 0.0;

float edge_at(float angle) {
	return 0.68 + 0.12 * sin(angle * 3.0 + seed * 9.0) + 0.08 * sin(angle * 5.0 + seed * 23.0)
		+ 0.06 * sin(angle * 9.0 + seed * 41.0);
}

void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float far = length(point);
	float open = smoothstep(0.0, 0.07, age) * (1.0 - smoothstep(0.55, 1.0, age) * 0.9);
	float inside = edge_at(atan(point.y, point.x)) * open - far;
	float shape = smoothstep(0.0, 0.035, inside);
	float rim = smoothstep(0.16, 0.0, inside);
	vec2 out_way = point / max(far, 0.001);
	float ripple = sin(far * 26.0 - age * 60.0) * 0.12 * (1.0 - smoothstep(0.0, 0.3, age));

	NORMAL = normalize(
		(VIEW_MATRIX * vec4(out_way.x * (rim * 0.9 + ripple), 1.0, out_way.y * (rim * 0.9 + ripple), 0.0)).xyz
	);
	ALBEDO = tint * mix(0.55, 1.25, rim);
	EMISSION = tint * (0.18 + rim * 0.5) * (1.0 - smoothstep(0.0, 0.6, age));
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = shape * mix(0.72, 0.95, rim) * (1.0 - smoothstep(0.8, 1.0, age));
}
