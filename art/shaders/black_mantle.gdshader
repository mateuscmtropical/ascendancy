shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// The black fire off one limb of who holds the sword (BlackMantle): it burns along the piece from
// one joint to the other, on a sheet that turns round it to face the eye and stands just behind it,
// so that it comes out of his outline, all round, and never covers him. The Y of the piece goes
// from joint to joint; lengths are in metres.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;
instance uniform vec3 blown = vec3(0.0, 1.0, 0.0);
// How thick the limb is (its half, m), how high it burns (m) and where in the strip its fire starts.
instance uniform vec3 form = vec3(0.1, 0.4, 0.0);
// 1 on the fire that burns on this side of him: thin, with the light in its edges.
instance uniform float near = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// His face, in the world: no fire is drawn between it and the eye.
uniform vec3 face = vec3(0.0);

varying vec2 spot;
varying vec2 wind;
varying float limb;
varying vec3 place;
// How much of the sheet is seen: a limb that points at the eye has it edge on, and its fire is a line.
varying float shown;


void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float around = form.x + form.y * 1.5;

	limb = length(axis);
	axis /= max(limb, 0.0001);

	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - from - axis * limb * 0.5);
	vec3 side = cross(axis, to_eye);

	shown = smoothstep(0.22, 0.6, length(side));
	side /= max(length(side), 0.0001);
	spot = vec2((UV.x * 2.0 - 1.0) * around, mix(-around, limb + around, 1.0 - UV.y));
	wind = vec2(dot(blown, side), dot(blown, axis));
	VERTEX = from + axis * spot.y + side * spot.x - to_eye * (form.x * 1.25 + 0.03) * mix(1.0, -1.0, near);
	place = VERTEX;
}


void fragment() {
	vec2 way = wind / max(length(wind), 0.001);
	vec2 ends = vec2(-form.x * 0.5, limb + form.x * 0.5);
	float tall = form.y * (0.35 + 0.65 * heat);
	// Alive: out of him each tongue bends in air that is never even, and the wind makes them roll.
	float out_of_him = smoothstep(0.0, 0.32, abs(spot.x) - form.x * 0.7);
	float blow = smoothstep(0.25, 0.9, abs(way.x));
	vec2 air = vec2(
		texture(noise, spot * vec2(0.62, 0.8) + vec2(form.z, -TIME * 0.62)).r,
		texture(noise, spot * vec2(0.7, 0.55) + vec2(0.5 - TIME * 0.7 * blow, form.z - TIME * 0.4)).r
	) - 0.5;
	vec2 bent = spot + air * vec2(0.13, 0.15 + 0.26 * blow) * out_of_him;

	bent.y += sin(abs(spot.x) * 10.0 - TIME * 9.0 + form.z * 17.0) * 0.03 * out_of_him * blow;
	// Blown, or seen along the wind, he burns in few and broad tongues: the small ones would be bristles.
	float torn = max(blow, 1.0 - smoothstep(0.45, 0.9, length(wind)));
	float great = flames_round(fire, bent, ends, form.x, way, tall * (1.0 + 0.45 * torn), 0.38 + 0.25 * torn, form.z, TIME);
	float small = flames_round(fire, bent, ends, form.x, way, tall * 0.55, 0.38, form.z + 0.43, TIME * 1.21 + 0.4) - 0.5 * torn;
	vec4 burn = laid_over(inked(great, 0.0), inked(small, 0.0));

	if (near > 0.0) {
		// On the ink of his body black fire is seen by its rim alone.
		float most = max(great, small);
		float rim = smoothstep(0.05, 0.2, most) * (1.0 - smoothstep(0.2, 0.55, most));

		burn = burn * 0.85 + vec4(ASH * rim * 0.16, 0.0);
		burn *= smoothstep(0.13, 0.27, length(cross(normalize(place - CAMERA_POSITION_WORLD), face - CAMERA_POSITION_WORLD)));
	}

	burn *= shown * off_border(UV) * smoothstep(0.0, 0.3, min(heat, 1.0));
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
