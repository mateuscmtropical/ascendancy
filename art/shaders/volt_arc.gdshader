shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	float edge = abs(UV.x);
	float core = 1.0 - smoothstep(0.035, 0.16, edge);
	float sheath = exp(-6.0 * edge);
	vec3 violet = vec3(0.19, 0.035, 0.96);
	vec3 plasma = mix(violet, vec3(0.04, 0.68, 1.0), sheath);
	ALBEDO = plasma * (2.0 * sheath + 0.55 * (1.0 - edge)) + vec3(1.9, 2.4, 2.5) * core;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.12, 1.0, edge));
}
