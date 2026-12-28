shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// What the sword of Eclipse leaves in the air (BladeTrail.look): the fire of its blade, torn off it
// by the cut. Tongues as long as any other fire of it stand on the blade and burn back along the way
// it came; what is farther back has let go and thins out in shreds. UV: how far behind the blade (m)
// and from the hand (0) to the point (1). UV2: how fresh (1 at the blade) and how wide (m).

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
const float LONG = 0.95;


void fragment() {
	float far = UV.x;
	float across = UV.y * UV2.y;
	vec2 air = vec2(
		texture(noise, vec2(across * 0.7 + 0.2, far * 0.5 - TIME * 0.7)).r,
		texture(noise, vec2(across * 0.9 - 0.3, far * 0.6 - TIME * 0.6 + 0.5)).r
	) - 0.5;
	float bent = across + air.x * 0.5 * smoothstep(0.05, 0.6, far);
	float back = far + air.y * 0.5 * smoothstep(0.05, 0.6, far);
	float rooted = smoothstep(0.22, 0.0, far) * 0.2;
	float great = fire_at(fire, bent / (LONG * 1.35) + 0.13, back / LONG, TIME) + rooted;
	float small = fire_at(fire, bent / (LONG * 0.8) + 0.57, back / (LONG * 0.6), TIME * 1.2 + 0.4) + rooted;
	float loose = 0.0;

	// Fire over fire behind it, each with less left.
	for (float step_of = 1.0; step_of < 4.0; step_of += 1.0) {
		float v = (back - step_of * LONG * 0.55) / LONG;

		loose = max(loose, fire_at(fire, bent / (LONG * 1.35) + step_of * 0.37, v, TIME + step_of * 0.23) * smoothstep(0.0, 0.25, v) - step_of * 0.1);
	}

	// It lets go of the point in shreds, never reaches the hand and burns out as it ages.
	float border = mix(0.8, 0.97, smoothstep(0.0, 0.5, far));
	float worn = smoothstep(0.6, 0.0, UV.y) * 0.5 + smoothstep(border - 0.14, border, UV.y + air.y * 0.25) * 0.8
		+ (1.0 - smoothstep(0.0, 0.75, UV2.x)) * 0.7;
	vec4 burn = laid_over(inked(loose - worn, 0.0), inked(great - worn, 0.0));

	burn = laid_over(burn, inked(small - worn, 0.0));
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
