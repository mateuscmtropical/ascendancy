shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// One tongue of black fire on a particle (BlackFire): one lick, smooth and whole, that sways up
// from where it burns, thin at the root and at the point, eaten by the fire (black_flames) and burnt
// out with its age. INSTANCE_CUSTOM.y is the age (0..1) and .z the seed of each one.

#include "res://art/shaders/black_window.gdshaderinc"
#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;
instance uniform float size = 1.0;
instance uniform vec4 body = vec4(0.0);

varying float age;
varying float seed;
varying vec2 lick;


void vertex() {
	float t = 1.0 - UV.y;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 flight = MODEL_MATRIX[1].xyz;
	float long = length(flight);
	vec3 up = normalize(flight / max(long, 0.0001) * 0.5 + vec3(0.0, 1.0, 0.001));
	vec3 side = cross(up, CAMERA_POSITION_WORLD - root);

	age = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z * 7.0 + float(INSTANCE_ID) * 0.618;
	lick = vec2(UV.x * 2.0 - 1.0, t);

	float high = long * size * (0.75 + 0.25 * smoothstep(0.0, 0.3, age)) * (0.55 + 0.45 * heat);

	side /= max(length(side), 0.0001);
	VERTEX = root + (side * (UV.x - 0.5) * 0.8 + up * (t * 1.35 - 0.06)) * high;
}


void fragment() {
	float up = lick.y;
	float clock = TIME * 5.0 + seed * 9.0;
	// It sways like a ribbon, more the higher it is, and its two borders not alike.
	float sway = (sin(up * 4.2 - clock) * 0.24 + sin(up * 8.5 - clock * 1.6) * 0.09) * up;
	float at = lick.x - sway;
	// Drawn in at the root, full just over it and hair-thin at the point.
	float wide = 0.36 * smoothstep(0.0, 0.42, up) * pow(max(1.0 - up, 0.0), 0.8) + 0.004;
	float bite = fire_at(fire, seed + lick.x * 0.16, 0.12 + up * 0.7, TIME + seed);
	float thick = (1.0 - abs(at) / wide) * (0.5 + 0.35 * (1.0 - up)) + (bite - 0.45) * 0.7;
	float seen = black_window(VERTEX, body, VIEW_MATRIX) * min(heat * 1.6, 1.0);

	// It is born and dies from its borders in.
	thick -= (1.0 - smoothstep(0.0, 0.2, age)) * 0.6 + smoothstep(0.4, 1.0, age) * 0.95 + (1.0 - seen) * 0.9;

	vec2 inside = smoothstep(vec2(0.0), vec2(0.14, 0.05), vec2(1.0 - abs(lick.x), min(up, 1.0 - up)));
	vec4 burn = inked(thick * inside.x * inside.y, 0.0) * smoothstep(0.0, 0.16, up);

	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
