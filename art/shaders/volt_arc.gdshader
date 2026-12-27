shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	float edge = abs(UV.x);
	float core = 1.0 - smoothstep(0.045, 0.21, edge);
	float sheath = exp(-6.0 * edge);
	vec3 violet = vec3(0.22, 0.006, 1.0);
	vec3 plasma = mix(violet, vec3(0.50, 0.14, 1.0), sheath);
	ALBEDO = plasma * (2.3 * sheath + 0.89 * (1.0 - edge)) + vec3(2.4, 2.8, 3.0) * core;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.12, 1.0, edge));
}
