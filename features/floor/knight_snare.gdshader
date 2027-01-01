shader_type spatial;
// The floor between the three places where the forsworn knight planted his blade (KnightSnare): threads of lightning that creep
// in from its corners and, when it bursts, all of it white with a star in the middle, that goes out. The mesh is the triangle
// itself; UV and UV2.x are how near each corner a place is (1 at the corner).
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float glow = 3.0;
uniform float cells = 0.85;
instance uniform vec4 power : source_color = vec4(0.68, 0.26, 1.0, 1.0);
// how far in the threads have crept; and since it burst, from 0 to 1
instance uniform float filled = 0.0;
instance uniform float burst = -1.0;

varying vec2 spot;

vec2 grain(vec2 at) {
	return fract(sin(vec2(dot(at, vec2(127.1, 311.7)), dot(at, vec2(269.5, 183.3)))) * 43758.5453);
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
	float edge = min(min(UV.x, UV.y), third);
	vec2 torn = vec2(sin(spot.y * 5.1 + spot.x * 2.3), sin(spot.x * 4.7 - spot.y * 3.1)) * 0.16;
	// it jumps, as lightning does
	vec2 at = (spot + torn) * cells + floor(TIME * 9.0) * vec2(0.013, 0.021);
	float thick = border(at);
	float thin = border(at * 2.7 + 7.0);
	float is_burst = step(0.0, burst);
	float left = 1.0 - max(burst, 0.0);
	// from the corners to the middle, where a corner is worth a third
	float crept = smoothstep(1.0 - filled * 0.75, 1.02 - filled * 0.7, corner);
	float reached = max(crept, is_burst);
	float width = mix(0.05, 0.13, is_burst * left);
	float threads = (1.0 - smoothstep(width * 0.3, width, thick)) + 0.55 * (1.0 - smoothstep(0.02, 0.07, thin));
	float around = exp(-thick * 7.0) * 0.4;
	float middle = exp(-(corner - 0.333) * 7.0) * is_burst * left * left;
	float white = is_burst * pow(left, 7.0);
	float rim = 1.0 - smoothstep(0.0, 0.03, edge);
	float light = (threads + around) * reached * mix(0.75, 1.3, is_burst) + middle * 1.6 + white * 1.6 + rim * (0.4 + filled * 0.6);
	float dies = is_burst > 0.5 ? pow(left, 0.8) : 1.0;

	ALBEDO = mix(power.rgb, vec3(1.0), clamp(threads * reached * (0.35 + 0.5 * is_burst * left) + white + middle * 0.6, 0.0, 0.92)) * light * dies * glow;
}
