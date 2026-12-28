shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// The blade of Eclipse (EclipseBlade): obsidian with a white-violet edge, so the sword is drawn as a
// line of light through its own black fire, and signs that run from the fist to the point. The
// guard stays dark, with only a rim of it. UV.x goes from -1 to +1 across the bevel, UV.y measures
// metres from the fist.

instance uniform float charge : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float edge = abs(UV.x);
	float blade = smoothstep(0.3, 0.42, UV.y);
	float light = sin(UV.y * 9.0 - TIME * 6.0) * 0.5 + 0.5;
	// Interpolated past the edge of a tiny triangle, a bare normal or a negative pow is not a number,
	// and the glow opens that one pixel into a white disc.
	float facing = min(abs(dot(NORMAL / max(length(NORMAL), 0.001), normalize(VIEW))), 1.0);
	float diamond = abs(fract(UV.y * 4.0) - 0.5) + edge * 0.62;
	float rune = (1.0 - smoothstep(0.015, 0.052, abs(diamond - 0.19))) * blade;
	float line = smoothstep(mix(0.9, 0.8, blade), 1.0, edge) * step(0.1, UV.y);
	vec3 steel = mix(vec3(0.002, 0.001, 0.006), vec3(0.007, 0.004, 0.016), step(UV.x, 0.0));
	vec3 violet = mix(vec3(0.42, 0.1, 1.5), vec3(1.1, 0.5, 2.4), light);

	steel += vec3(0.014, 0.009, 0.034) * pow(facing, 14.0);
	steel += vec3(0.014, 0.003, 0.045) * pow(1.0 - facing, 4.0);
	ALBEDO = steel + violet * rune * (0.55 + charge * 1.6)
		+ mix(violet, vec3(2.2, 1.9, 2.8), 0.55 * blade) * line
			* mix(0.3, 0.9 + 0.3 * light + charge * 1.5, blade);
}
