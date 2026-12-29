shader_type spatial;
// The air a great blade parts (BladeTrail.wear): a sheet of thin glass combed in the way of the cut,
// see-through, with one bright line where the point went. UV.x is how fresh the place is (0 gone, 1
// at the blade), UV.y goes from the inner edge to the point.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 fresh : source_color = vec4(0.62, 0.84, 1.0, 1.0);
uniform vec4 aged : source_color = vec4(0.1, 0.24, 0.95, 1.0);
uniform float glow = 1.5;
uniform float line_glow = 3.4;
uniform float thickness : hint_range(0.0, 1.0) = 0.42;

float grain(float at) {
	return fract(sin(floor(at) * 91.7) * 43758.5453);
}

float hairs(float at) {
	return mix(grain(at), grain(at + 1.0), smoothstep(0.0, 1.0, fract(at)));
}

void fragment() {
	float life = clamp(UV.x, 0.0, 1.0);
	float across = clamp(UV.y, 0.0, 1.0);
	// the hairs bend a little on their way, or they would be the rings of a record
	float bent = across + sin(life * 5.0) * 0.012;
	float combed = hairs(bent * 23.0) * 0.55 + hairs(bent * 61.0 + 7.0) * 0.45;
	float sheet = smoothstep(0.0, 0.75, across) * (0.25 + 0.95 * combed * combed);
	// what is left of an old cut is its hairs, and then its line
	float worn = smoothstep(0.0, 0.7, life - (1.0 - combed) * 0.45);
	float rim = smoothstep(0.915, 0.965, across) * (1.0 - smoothstep(0.985, 1.0, across));
	float front = 1.0 - 0.55 * smoothstep(0.9, 1.0, life);
	float body = sheet * worn * front * thickness;
	float line = rim * smoothstep(0.0, 0.35, life);
	vec3 tone = mix(aged.rgb, fresh.rgb, life * life);

	ALBEDO = tone * (body * glow + line * line_glow);
	ALPHA = clamp(body * 0.55 + line * 0.5, 0.0, 1.0);
}
