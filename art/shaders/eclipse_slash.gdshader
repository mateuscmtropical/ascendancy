shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// The crescent a blow of Eclipse opens (EclipseSlash): black fire rooted on its outer edge, that is
// white, with its tongues blown back and in towards the hand, and others that burst out of that edge
// and are left behind by it. UV: along the way of the point and from the hand out. UV2: how long the
// way is and how wide it is (m).

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// How far the blade has got (0 to 1), and how much of the crescent is gone.
instance uniform float head : hint_range(0.0, 1.0) = 0.0;
instance uniform float gone : hint_range(0.0, 1.0) = 0.0;

// How far out of the edge the fire bursts (m).
const float CROWN = 0.62;


void fragment() {
	float along = UV.x * UV2.x;
	float behind = (head - UV.x) * UV2.x;
	float depth = (1.0 - UV.y) * UV2.y - CROWN;
	// Broad at the blade, drawn out to a point where it began, and it burns from there on.
	float body = smoothstep(gone * 0.75, gone * 0.75 + 0.5, UV.x) * smoothstep(-0.02, 0.12, behind + gone);
	float broad = (UV2.y - CROWN) * mix(0.1, 0.95, pow(body, 0.6)) * (1.0 - gone * 0.8);
	float ragged = (texture(noise, vec2(along * 0.35 + 0.3, depth * 0.5 - TIME * 0.4)).r - 0.5) * 0.45;
	float v = depth / max(broad, 0.01) + ragged * smoothstep(0.1, 0.8, depth / max(broad, 0.01));
	float swept = along + depth * 1.35;
	float great = fire_at(fire, swept / 2.1, v * 0.86, TIME * 0.7);
	float small = fire_at(fire, swept / 1.1 + 0.4, v * 0.98, TIME * 0.9 + 0.3);
	float full = smoothstep(0.85, 0.0, v) * 0.85;
	float seen = smoothstep(0.0, 0.03, behind + gone) * smoothstep(0.0, 0.12, body);
	float torn = gone * gone * 0.7;
	vec4 burn = laid_over(
		inked((great + full - torn) * step(v, 1.0), 0.0), inked((small + full * 0.7 - torn) * step(v, 1.0), 0.0)
	);

	// Streaks of ash light run with the blade.
	float streak = texture(noise, vec2(along * 0.16 - TIME * 0.2, UV.y * 5.3)).r * 0.6
		+ texture(noise, vec2(along * 0.4, UV.y * 12.7 + 0.4)).r * 0.4;

	burn.rgb += ASH * smoothstep(0.56, 0.72, streak) * burn.a * 0.42 * (1.0 - gone);

	// The edge: a hard white light, thick at the blade and a hair where it began.
	float thick = mix(0.008, 0.06, body) * (1.0 - gone * 0.9);
	float rim = smoothstep(thick, thick * 0.35, abs(depth - 0.05 - thick * 0.6));
	float glow = exp(-max(depth - 0.05, 0.0) / (0.05 + 0.1 * body)) * smoothstep(0.0, 0.05, depth) * 0.3 * body;

	burn.rgb += vec3(1.0, 0.99, 1.0) * (rim * 2.2 + glow) * (1.0 - gone);
	burn.a = max(burn.a, rim * (1.0 - gone));
	burn *= smoothstep(0.0, 0.03, depth);

	// Out of the edge: the higher the farther from it, and the older the more it comes apart.
	float out_of_it = max(-depth, 0.0) / (CROWN * mix(0.25, 1.0, body));
	float blown = along + max(-depth, 0.0) * 1.6;
	float burst = fire_at(fire, blown / 1.5 + 0.2, out_of_it, TIME * 0.9)
		+ smoothstep(0.4, 0.0, out_of_it) * 0.3 * (1.0 - gone);
	float lick = fire_at(fire, blown / 0.8 + 0.7, out_of_it * 1.5, TIME * 1.1 + 0.5);
	vec4 crown = laid_over(inked(burst - torn, 0.0), inked(lick - torn, 0.0));

	burn = laid_over(burn, crown * smoothstep(0.02, -0.01, depth) * smoothstep(0.05, 0.3, body));
	burn *= seen * smoothstep(1.0, 0.8, gone);

	// What is left of a crescent seen edge on would hang in the air as a wire: that part goes out first.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)) + vec3(0.0, 0.0, 1e-9));
	float facing = abs(dot(face, normalize(VERTEX)));

	burn *= mix(1.0, smoothstep(0.1, 0.3, facing), smoothstep(0.02, 0.2, gone));
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
