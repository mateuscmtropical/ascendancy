shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// One lick of black fire, or a puff of its smoke, on a particle (BlackFire): a tongue that sways,
// climbs and is eaten by the noise that runs up through it. The heart swallows the light; what
// glows is only the skin where it burns, violet, broken, brighter while it is young.
// INSTANCE_CUSTOM.y is the age (0..1) and .z the seed of each one.

#include "res://art/shaders/black_window.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// 0: a tongue, 1: smoke.
uniform float smoke = 0.0;
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;
instance uniform float size = 1.0;
instance uniform vec4 body = vec4(0.0);

varying float age;
varying float seed;
varying vec2 lick;


void vertex() {
	float t = 1.0 - UV.y;
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 flight = MODEL_MATRIX[1].xyz;
	float long = length(flight);
	vec3 up = normalize(flight / max(long, 0.0001) + vec3(0.0, mix(0.55, 2.0, smoke), 0.001));
	vec3 side = cross(up, CAMERA_POSITION_WORLD - centre);

	age = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z * 7.0 + float(INSTANCE_ID) * 0.618;
	lick = vec2(UV.x * 2.0 - 1.0, t);

	float grown = mix(mix(0.45, 1.0, smoothstep(0.0, 0.3, age)), 0.5 + 0.9 * age, smoke);
	float sway = sin(t * 4.2 - TIME * 7.0 + seed * 9.0) * 0.17 * t * t * (1.0 - smoke);
	float high = long * size * grown * (0.55 + 0.45 * heat);

	side /= max(length(side), 0.0001);
	VERTEX = centre + (side * ((UV.x - 0.5) * mix(0.5, 1.0, smoke) + sway) + up * (t - 0.3)) * high;
}


void fragment() {
	float climb = TIME * mix(0.75, 0.16, smoke);
	vec2 way = vec2(lick.x * 0.17 + seed * 0.37, lick.y * 0.26 - climb + seed);
	float broad = texture(noise, way).r;
	float fine = texture(noise, way * vec2(2.9, 1.5) + vec2(0.13, -climb * 0.6)).r;
	float bent = lick.x + (broad - 0.5) * 1.3 * mix(lick.y, 0.6, smoke);
	float seen = black_window(VERTEX, body, VIEW_MATRIX) * min(heat * 1.6, 1.0);

	if (smoke > 0.5) {
		float away = length(vec2(bent, lick.y * 2.0 - 1.0 + (fine - 0.5) * 0.7));
		float cloud = smoothstep(1.0, 0.1, away + (broad - 0.45) * 0.9);

		cloud *= smoothstep(0.0, 0.2, age) * smoothstep(1.0, 0.35, age) * 0.62 * seen;
		ALBEDO = vec3(0.022, 0.012, 0.045) * cloud;
		ALPHA = cloud;
	} else {
		// Round at the root, drawn out to a point, and more torn the higher and the older.
		float waist = smoothstep(-0.25, 0.2, lick.y) * pow(clamp(1.0 - lick.y, 0.0, 1.0), 0.75);
		float ink = waist * 0.95 - abs(bent);

		// Whole at the root, in hairs at the point: it is the point that comes apart.
		ink -= (fine * 0.65 + broad * 0.35 - 0.42) * (0.25 + 1.5 * lick.y * lick.y);
		ink -= smoothstep(0.45, 1.0, age) * 0.85 + (1.0 - seen) * 0.9;

		// No hard root: it comes out of nothing, it does not stand on a point.
		float root = smoothstep(0.02, 0.32, lick.y);
		float black = smoothstep(0.0, 0.24, ink) * seen * root;
		float skin = smoothstep(-0.24, 0.03, ink) * smoothstep(0.34, 0.03, ink);
		float alight = smoothstep(0.42, 0.78, texture(noise, way * 1.7 + vec2(0.31, 0.2)).r);

		skin *= (0.1 + 0.9 * alight * (0.35 + 0.65 * lick.y)) * (1.0 - 0.75 * age) * (0.55 + 0.45 * heat) * seen * root;
		ALBEDO = vec3(0.004, 0.001, 0.01) * black + vec3(0.34, 0.05, 1.0) * skin * 0.75;
		ALBEDO += vec3(1.3, 0.5, 2.1) * pow(clamp(skin, 0.0, 1.0), 3.0) * 0.9;
		ALPHA = clamp(max(black, skin * 0.35), 0.0, 1.0);
	}
}
