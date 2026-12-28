shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// One tongue of black fire on a particle (BlackFire): a piece of the fire (black_flames) that stands
// up from where it burns, full at the root and coming apart at the point, and burns out with its
// age. INSTANCE_CUSTOM.y is the age (0..1) and .z the seed of each one.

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
	VERTEX = root + (side * (UV.x - 0.5) * 1.25 + up * (t * 1.35 - 0.06)) * high;
}


void fragment() {
	float thick = fire_at(fire, seed + lick.x * 0.3, lick.y, TIME + seed);
	float seen = black_window(VERTEX, body, VIEW_MATRIX) * min(heat * 1.6, 1.0);

	// Round at the root and drawn in to a point; it is born and dies from its borders in.
	thick += smoothstep(0.3, 0.0, lick.y) * 0.25;
	thick -= lick.x * lick.x * mix(0.55, 0.9, lick.y);
	thick -= (1.0 - smoothstep(0.0, 0.2, age)) * 0.5 + smoothstep(0.45, 1.0, age) * 0.9 + (1.0 - seen) * 0.9;

	// No hard root: it comes out of the ground.
	vec4 burn = inked(thick, 0.0) * smoothstep(0.02, 0.2, lick.y + (thick - 0.4) * 0.12);

	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
