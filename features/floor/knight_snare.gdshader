shader_type spatial;
// The floor between the three places where the forsworn knight planted his blade (KnightSnare): bits of lightning that come and
// go, more and more of them, and creep in from the corners; when it bursts all of them light up at once round a middle that is
// white for a blink and then glows, where the roots of KnightRoots grow. The mesh is the triangle itself; UV and what is left
// of it are how near each corner a place is (1 at the corner).
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float glow = 3.0;
uniform float cells = 0.8;
instance uniform vec4 power : source_color = vec4(0.68, 0.26, 1.0, 1.0);
// how far in the threads have crept; and since it burst, from 0 to 1
instance uniform float filled = 0.0;
instance uniform float burst = -1.0;

varying vec2 spot;

vec2 grain(vec2 at) {
	return fract(sin(vec2(dot(at, vec2(127.1, 311.7)), dot(at, vec2(269.5, 183.3)))) * 43758.5453);
}

vec2 noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = smoothstep(vec2(0.0), vec2(1.0), fract(at));

	return mix(
			mix(grain(cell), grain(cell + vec2(1.0, 0.0)), inside.x),
			mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), inside.x),
			inside.y);
}

float border(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = fract(at);
	float near = 8.0;
	float next = 8.0;

	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 step_to = vec2(float(x), float(y));
			float away = length(step_to + grain(cell + step_to) - inside);

			if (away < near) {
				next = near;
				near = away;
			} else if (away < next) {
				next = away;
			}
		}
	}

	return next - near;
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float third = 1.0 - UV.x - UV.y;
	float corner = max(max(UV.x, UV.y), third);
	float jump = floor(TIME * 14.0);
	// torn twice over: lightning has no curves
	vec2 torn = (noise(spot * 3.1) - 0.5) * 0.55 + (noise(spot * 9.7 + jump * 0.37) - 0.5) * 0.2;
	vec2 at = (spot + torn) * cells;
	float thick = border(at);
	float thin = border(at * 2.6 + 7.0);
	float is_burst = step(0.0, burst);
	float left = 1.0 - max(burst, 0.0);
	// from the corners to the middle, where a corner is worth a third
	float crept = smoothstep(1.0 - filled * 0.75, 1.04 - filled * 0.68, corner);
	float bits = smoothstep(0.86 - filled * 0.42, 0.9 - filled * 0.42, noise(spot * 1.15 + jump * 5.3).x);
	float reached = max(crept * 0.55, bits) * mix(1.0, pow(left, 6.0), is_burst);
	float threads = (1.0 - smoothstep(0.012, 0.05, thick)) + 0.5 * (1.0 - smoothstep(0.015, 0.06, thin));
	float around = exp(-thick * 7.0) * 0.35;
	float middle = exp(-(corner - 0.333) * 5.5) * is_burst * left * left;
	float white = is_burst * pow(left, 8.0) * exp(-pow((corner - 0.333) / 0.13, 2.0));
	float light = (threads + around) * reached + middle * 0.8 + white * 2.0;

	ALBEDO = mix(power.rgb, vec3(1.0), clamp(threads * reached * 0.75 + white + middle * 0.25, 0.0, 0.92)) * light * glow;
}
