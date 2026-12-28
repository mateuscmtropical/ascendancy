shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// What the sword of Eclipse leaves in the air (BladeTrail.look): the fire of its blade, torn off it
// by the cut. It is rooted on the blade and burns back along the way it came, thick where it is
// fresh and in tongues, with air between them, where it is old. UV.x is how fresh it is (1 at the
// blade), UV.y goes from the hand to the point.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;


void fragment() {
	// Its end hangs in fingers, some long and some short.
	float torn = texture(noise, vec2(UV.y * 2.6 + 0.4, TIME * 0.4)).r - 0.5;
	float old = max((1.0 - UV.x) * (1.0 + torn * 2.2), 0.0);
	float sway = texture(noise, vec2(UV.y * 0.9 + 0.2, old * 0.8 - TIME * 0.7)).r - 0.5;
	float at = UV.y + sway * 0.16 * old;
	float fresh = smoothstep(0.3, 0.0, old) * 0.16;
	float great = fire_at(fire, at * 0.62 + 0.13, old * 0.96, TIME) + fresh;
	float small = fire_at(fire, at * 1.15 + 0.57, old * 1.3, TIME * 1.2 + 0.4) + fresh;
	// It lets go of the point in shreds and never reaches the hand.
	float worn = smoothstep(0.6, 0.0, UV.y) * 0.5 + smoothstep(0.82, 1.0, UV.y + sway * 0.3) * 0.5 + old * 0.12 + smoothstep(0.35, 0.85, old) * 0.8;
	vec4 burn = laid_over(inked(great - worn, 0.0), inked(small - worn, 0.0));

	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
