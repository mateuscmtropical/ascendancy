shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// The ground under the last blow of Eclipse (EclipseCrush), on a flat sheet: cracks of white light
// that cool, scorched black in the middle, and a ring of black fire that runs outward.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// The ring: 1 when it has got to the border. gone: 1 when nothing is left.
instance uniform float run = 0.0;
instance uniform float gone : hint_range(0.0, 1.0) = 0.0;


float chance(float of) {
	return fract(sin(of * 91.7 + 3.1) * 4375.85);
}


// count cracks round the middle, none longer than reach, wide at their root (all in reaches of it);
// grain is the size of a pixel there: thinner than that a crack pales instead of breaking up in dots.
float cracks(float far, float round_it, float count, float seed, float wide, float reach, float grain) {
	float best = 0.0;

	for (float beside = -1.0; beside < 2.0; beside += 1.0) {
		float one = mod(floor(round_it * count) + beside + count, count) + seed;
		float way = (one - seed + 0.5 + (chance(one) - 0.5) * 0.7) / count;
		float aside = fract(round_it - way + 0.5) - 0.5;
		float end = reach * mix(0.45, 1.0, chance(one + 0.37));
		// It breaks one way and the other, a straight piece at a time.
		float step_of = far * 13.0 + one * 7.0;
		float bend = mix(chance(floor(step_of)), chance(floor(step_of) + 1.0), fract(step_of)) - 0.5;
		float across = abs(far * sin(aside * TAU) + bend * 0.09 * smoothstep(0.0, 0.25, far));
		float half_wide = wide * (1.0 - far / max(end, 0.001)) * mix(0.55, 1.3, chance(floor(step_of) + 0.5));

		float drawn = max(half_wide, grain);

		best = max(best, smoothstep(drawn, drawn * 0.3, across) * step(far, end) * clamp(half_wide / drawn, 0.0, 1.0));
	}

	return best;
}


void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float round_it = turn / TAU;
	// It never runs as a circle: some ways it gets far and others not.
	float uneven = texture(noise, vec2(round_it * 2.0, 0.31)).r * 0.6 + texture(noise, vec2(round_it * 5.0, 0.77)).r * 0.4;
	float front = (1.0 - pow(1.0 - clamp(run, 0.0, 1.0), 2.2)) * (0.62 + 0.6 * uneven);
	float cooled = 1.0 - smoothstep(0.08, 0.7, gone);
	// Scorched, ragged.
	float rough = texture(noise, at * 0.9).r;
	float scorched = smoothstep(0.6, 0.1, far + (rough - 0.5) * 0.7) * smoothstep(0.0, 0.2, run) * (1.0 - smoothstep(0.5, 1.0, gone));
	vec4 burn = vec4(vec3(0.0), scorched * 0.88);
	// Cracks run out from where it fell, broken at every step, and close to a hair at their end.
	float grain = length(fwidth(at)) * 0.7;
	float crack = max(
		cracks(far, round_it, 9.0, 0.0, 0.019, front, grain),
		cracks(far, round_it, 14.0, 5.3, 0.011, front * 0.55, grain)
	);

	crack *= smoothstep(0.015, 0.05, far);
	burn.rgb = mix(burn.rgb, vec3(0.0), crack);
	burn.a = max(burn.a, crack * (1.0 - smoothstep(0.7, 1.0, gone)));
	burn.rgb += vec3(1.0, 0.99, 1.0) * smoothstep(0.35, 1.0, crack) * 2.2 * cooled;
	// The ring runs out and burns down behind itself.
	float behind = (front - far) / 0.4;
	float ring = fire_at(fire, round_it * 4.0, behind, TIME) + fire_at(fire, round_it * 7.0 + 0.3, behind * 1.4, TIME * 1.2) * 0.8;
	float left = 1.0 - smoothstep(0.5, 1.25, run);

	ring = (ring + smoothstep(0.25, 0.0, behind) * step(0.0, behind) * 0.4) * left;
	burn = laid_over(burn, inked(ring, 0.0));
	burn.rgb += vec3(1.0) * smoothstep(0.022, 0.0, abs(front - far)) * 1.3 * (1.0 - smoothstep(0.25, 0.8, run)) * smoothstep(0.35, 0.6, rough + 0.12);
	burn *= smoothstep(1.0, 0.86, far);
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
