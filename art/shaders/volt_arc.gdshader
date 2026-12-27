shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	float edge = abs(UV.x);
	float core = 1.0 - smoothstep(0.032, 0.205, edge);
	float sheath = exp(-6.0 * edge);
	vec3 blue = vec3(0.001, 0.055, 1.25);
	vec3 plasma = mix(blue, vec3(0.005, 0.60, 1.0), sheath);
	ALBEDO = plasma * (2.3 * sheath + 0.89 * (1.0 - edge)) + vec3(1.43, 1.65, 1.9) * core;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.23, 1.0, edge));
}
