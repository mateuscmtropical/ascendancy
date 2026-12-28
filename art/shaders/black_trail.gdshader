shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// What the sword of Eclipse leaves in the air (BladeTrail.look): one stroke of a dry brush. Full at
// the blade, it opens in long streaks along the way of the cut and is eaten from its tail and from
// the side of the hand. UV.x is how fresh it is (1 at the blade), UV.y goes from the hand to the point.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;


void fragment() {
	float old = 1.0 - UV.x;
	float hair = texture(noise, vec2(UV.y * 1.9 + 0.2, old * 0.35 - TIME * 0.2)).r;
	float thin = texture(noise, vec2(UV.y * 5.5 + 0.7, old * 0.6 + TIME * 0.3)).r;
	float brush = hair * 0.6 + thin * 0.4;
	float ink = brush - mix(0.08, 0.98, pow(clamp(old, 0.0, 1.0), 0.7));

	ink -= smoothstep(0.55, 0.0, UV.y) * 0.55;
	ink = min(ink, (1.0 - UV.y) * 5.0 + 0.02);

	float soft = clamp(fwidth(ink), 0.002, 0.2);
	float black = smoothstep(-soft, soft, ink);
	float thread = smoothstep(3.0 * soft, 0.6 * soft, abs(ink - soft)) * smoothstep(0.45, 0.7, thin);

	ALBEDO = ASH * thread * 0.02 * black;
	ALPHA = black;
}
