shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The threads of light of the spirit bow (BowSparks): the little bolts that jump along it and the
// streaks that rush to the point of a drawn arrow. UV.x goes across a thread, COLOR.a is its light.

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.38, 1.0);
uniform float energy = 2.4;


void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float light = smoothstep(0.0, 1.0, across) * COLOR.a;
	float white = smoothstep(0.55, 1.0, across);

	ALBEDO = mix(pow(tint.rgb, vec3(2.0)), vec3(1.0), white * 0.85) * energy * light;
	ALPHA = light * 0.7;
}
