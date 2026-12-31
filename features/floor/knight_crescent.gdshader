shader_type spatial;
// A cut of the forsworn knight that left his blade (KnightCrescent): the bright line of the edge ahead, and behind it the
// glass of the cut combed the way it flies, torn into threads at its back. UV.x goes from one horn to the other, UV.y from
// the back (0) to the edge (1).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float glow = 1.7;
uniform float line_glow = 3.8;
instance uniform vec4 power : source_color = vec4(0.2, 0.55, 1.0, 1.0);
instance uniform float fade = 1.0;

float grain(float at) {
	return fract(sin(floor(at) * 91.7) * 43758.5453);
}

float hairs(float at) {
	return mix(grain(at), grain(at + 1.0), smoothstep(0.0, 1.0, fract(at)));
}

void fragment() {
	float horn = 1.0 - abs(UV.x * 2.0 - 1.0);
	float ahead = UV.y;
	float comb = hairs(UV.x * 34.0 + sin(TIME * 9.0) * 0.2) * 0.55 + hairs(UV.x * 83.0 - TIME * 3.0) * 0.45;
	float torn = smoothstep((1.0 - comb) * 0.75, 1.0, ahead);
	float body = torn * (0.35 + 0.8 * comb) * smoothstep(0.0, 0.25, horn);
	float edge = smoothstep(0.86, 0.95, ahead) * (1.0 - smoothstep(0.985, 1.0, ahead)) * smoothstep(0.0, 0.1, horn);
	float runs = 0.8 + 0.2 * sin(ahead * 22.0 + TIME * 40.0);
	float light = (body * 0.6 * runs + edge) * fade;

	ALBEDO = mix(power.rgb, vec3(1.0), clamp(edge * 0.75 + body * ahead * 0.2, 0.0, 0.85)) * (body * glow + edge * line_glow + 0.3);
	ALPHA = clamp(light, 0.0, 1.0);
}
