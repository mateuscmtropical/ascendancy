shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// What a spirit arrow drags behind it (MagicArrow): two crossed sheets of torn light, white next to
// the arrow. UV.y goes from the arrow (0) to the end of the tail (1).

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.38, 1.0);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float energy = 2.0;
uniform float cover = 0.75;


void fragment() {
	// Interpolated past the edge of a tiny triangle UV.y goes over 1: a negative pow is not a number,
	// and the glow opens that one pixel into a white disc.
	float left = clamp(1.0 - UV.y, 0.0, 1.0);
	float across = abs(UV.x - 0.5) * 2.0;
	float torn = texture(noise, vec2(UV.x * 0.9, UV.y * 0.55 - TIME * 3.2)).r;
	float width = mix(0.55, 1.0, UV.y) * (0.35 + 0.8 * torn);
	float body = smoothstep(width, width * 0.25, across) * smoothstep(0.0, 0.03, UV.y);
	float light = body * pow(left, 1.3) * smoothstep(UV.y * 0.75, UV.y * 0.75 + 0.3, torn + 0.25) * fade;
	float white = smoothstep(0.35, 0.0, across) * pow(left, 3.0);

	ALBEDO = mix(pow(tint.rgb, vec3(2.3)), vec3(1.0, 0.98, 0.93), white) * energy * light;
	ALPHA = light * cover;
}
