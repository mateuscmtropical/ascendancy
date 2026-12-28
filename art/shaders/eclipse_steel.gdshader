shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

instance uniform float charge : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// UV.x goes from -1 to +1 across the bevel. UV.y measures metres from the fist.
	float edge = abs(UV.x);
	float light = sin(UV.y * 14.0 - TIME * 7.0);
	float diamond = abs(fract(UV.y * 4.0) - 0.5) + edge * 0.62;
	float rune = (1.0 - smoothstep(0.015, 0.052, abs(diamond - 0.19))) * step(0.23, UV.y);
	float glint = smoothstep(0.78, 0.99, edge);
	vec3 steel = mix(vec3(0.002, 0.001, 0.009), vec3(0.05, 0.021, 0.10), step(UV.x, 0.0));
	vec3 glow = mix(vec3(0.53, 0.04, 1.0), vec3(3.4, 0.66, 1.24), light * 0.5 + 0.5);
	ALBEDO = steel + glow * (rune + glint + charge * 0.07) * (0.73 + charge * 1.9);
}
