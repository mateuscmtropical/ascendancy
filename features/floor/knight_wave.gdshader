shader_type spatial;
// The round wave of light that runs out of the leap of the forsworn knight (WaveRing.shine): a low wall of threads that
// stand on the floor, white at their foot. UV.y = 0 on the floor and 1 at the crest, UV.x goes round.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float glow = 2.6;
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 power : source_color = vec4(0.2, 0.55, 1.0, 1.0);

float grain(float at) {
	return fract(sin(floor(at) * 91.7) * 43758.5453);
}

float hairs(float at) {
	return mix(grain(at), grain(at + 1.0), smoothstep(0.0, 1.0, fract(at)));
}

void fragment() {
	float threads = hairs(UV.x * 190.0 + TIME * 3.0) * 0.6 + hairs(UV.x * 470.0 - TIME * 5.0) * 0.4;
	float height = 0.25 + 0.75 * threads;
	float flame = 1.0 - smoothstep(height * 0.35, height, UV.y);
	float foot = 1.0 - smoothstep(0.0, 0.16, UV.y);

	ALBEDO = mix(power.rgb, vec3(1.0), clamp(foot * 0.8 + flame * threads * 0.3, 0.0, 0.9)) * glow;
	ALPHA = clamp(flame * (0.35 + 0.65 * threads) + foot * 0.7, 0.0, 1.0) * fade;
}
