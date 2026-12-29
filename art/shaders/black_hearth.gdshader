shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// Black fire that stays where it was lit (BlackFire): a patch of floor, or a body that burns from
// its feet to over its head. The same live fire as the sword's (black_flames), rooted, on a sheet
// that stands and turns to face the eye. In metres.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
// How wide the fire is, how high it burns, how tall what burns is (0 = the floor) and how far
// behind its middle the sheet stands.
instance uniform vec4 shape = vec4(0.6, 0.85, 0.0, 0.0);
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;

varying vec2 spot;
varying float seed;


void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 to_eye = CAMERA_POSITION_WORLD - root;

	to_eye.y = 0.0;
	to_eye /= max(length(to_eye), 0.001);
	seed = fract(dot(root.xz, vec2(0.371, 0.713)) * step(shape.z, 0.0) + float(INSTANCE_ID) * 0.37);
	spot = vec2((UV.x * 2.0 - 1.0) * shape.x * 1.6, (1.0 - UV.y) * (shape.z + shape.y) - 0.04);
	VERTEX = root + (vec3(to_eye.z, 0.0, -to_eye.x) * spot.x + vec3(0.0, spot.y, 0.0) - to_eye * shape.w) * size;
}


void fragment() {
	float across = abs(spot.x) / shape.x;
	float low = 1.0 - min(heat, 1.0);
	float clock = TIME + seed * 5.0;
	float great;
	float small;

	if (shape.z > 0.0) {
		// Out of both his sides, wide at the shoulders and close at the feet, and over his head.
		float wide = shape.x * mix(0.34, 0.6, smoothstep(0.1, 0.75, spot.y / shape.z));
		vec2 ends = vec2(0.05, shape.z * 0.86);

		great = flames_round(fire, spot, ends, wide, vec2(0.0, 1.0), shape.y, 0.27, seed, clock);
		small = flames_round(fire, spot, ends, wide * 0.8, vec2(0.0, 1.0), shape.y * 0.65, 0.33, seed + 0.4, clock * 1.2);
	} else {
		// High in its middle and low where it dies out.
		float high = shape.y * (1.0 - 0.6 * smoothstep(0.45, 1.2, across)) * (0.6 + 0.4 * min(heat, 1.0));
		// It burns out of a round patch, seen from above, whose border is not even.
		float foot = 0.13 * across * across + 0.022 * sin(spot.x * 19.0 + seed * 9.0) + 0.014 * sin(spot.x * 43.0 - seed * 7.0);
		float v = (spot.y - foot) / high;
		float rooted = smoothstep(0.3, 0.0, v) * 0.2 - pow(across, 4.0) * 0.5;

		great = fire_at(fire, spot.x / (shape.y * 1.5) + seed, v, clock) + rooted;
		small = fire_at(fire, spot.x / (shape.y * 0.95) + seed + 0.5, v * 1.7, clock * 1.25) + rooted;
	}

	vec4 burn = laid_over(inked(great - low, 0.0), inked(small - low, 0.0));

	burn *= smoothstep(1.0, 0.88, abs(UV.x * 2.0 - 1.0));
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
