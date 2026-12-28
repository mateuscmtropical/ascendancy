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
	// Cracks run out from where it fell, bending, and split on the way.
	float long_one = abs(texture(noise, vec2(round_it * 3.0, far * 0.22 + 0.1)).r - 0.5);
	float short_one = abs(texture(noise, vec2(round_it * 7.0 + 0.4, far * 0.5 + 0.6)).r - 0.5);
	float open = 0.05 * smoothstep(front * 0.95, 0.05, far) + 0.0001;
	float crack = max(smoothstep(open, open * 0.35, long_one), smoothstep(open * 0.7, open * 0.2, short_one) * smoothstep(0.55, 0.3, far));

	crack *= smoothstep(front * 0.95, front * 0.8, far) * smoothstep(0.02, 0.09, far);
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
