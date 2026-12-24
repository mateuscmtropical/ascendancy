shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Blown glass of the bag's bottles: almost nothing in the middle, thick and pale at the rim, with the reflection of a
// window painted on the shoulder. The window lies on the view, not on the bottle, so it reads the same from any side.

uniform vec3 tint : source_color = vec3(0.84, 0.95, 0.97);
uniform float middle : hint_range(0.0, 1.0) = 0.07;
uniform float rim : hint_range(0.0, 1.0) = 0.86;
uniform float rim_power = 2.6;
uniform float window : hint_range(0.0, 1.0) = 0.85;

float pane(vec2 spot, vec2 center, vec2 size, float soft) {
	vec2 gap = abs(spot - center) - size;

	return 1.0 - smoothstep(-soft, soft, max(gap.x, gap.y));
}

void fragment() {
	vec2 facing = vec2(NORMAL.x + NORMAL.y * 0.22, NORMAL.y);
	float edge = pow(1.0 - clamp(NORMAL.z, 0.0, 1.0), rim_power);
	float light = pane(facing, vec2(-0.36, 0.44), vec2(0.13, 0.2), 0.025);
	float bar = pane(facing, vec2(-0.36, 0.42), vec2(0.016, 0.3), 0.012);
	float bounce = smoothstep(0.62, 0.9, dot(NORMAL.xy, normalize(vec2(0.62, -0.7))));

	light = max(light - bar, 0.0) * window;
	ALBEDO = tint;
	EMISSION = vec3(light) + tint * bounce * 0.22;
	ALPHA = clamp(mix(middle, rim, edge) + light + bounce * 0.18, 0.0, 1.0);
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
}
