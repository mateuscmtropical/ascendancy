shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// The black fire off one limb of who holds the sword (BlackMantle): it burns along the piece from
// one joint to the other, on a sheet that turns round it to face the eye and stands just behind it,
// so that it comes out from behind the arm or the back and never covers him. The Y of the piece goes
// from joint to joint; lengths are in metres.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;
instance uniform vec3 blown = vec3(0.0, 1.0, 0.0);
// How thick the limb is (its half, m), how high it burns (m) and where in the strip its fire starts.
instance uniform vec3 form = vec3(0.1, 0.4, 0.0);

varying vec2 spot;
varying vec2 wind;
varying float limb;


void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float around = form.x + form.y * 1.5;

	limb = length(axis);
	axis /= max(limb, 0.0001);

	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - from - axis * limb * 0.5);
	vec3 side = cross(axis, to_eye);

	side /= max(length(side), 0.0001);
	spot = vec2((UV.x * 2.0 - 1.0) * around, mix(-around, limb + around, 1.0 - UV.y));
	wind = vec2(dot(blown, side), dot(blown, axis));
	// The fire of his back leans, but does not lie down.
	wind.x = limb > 1.0 ? clamp(wind.x, -0.42 * wind.y, 0.42 * wind.y) : wind.x;
	VERTEX = from + axis * spot.y + side * spot.x - to_eye * (form.x * 1.25 + 0.03);
}


void fragment() {
	vec2 way = wind / max(length(wind), 0.001);
	float share = min(heat, 1.0);
	float tall = form.y * (0.35 + 0.65 * heat);
	vec2 great = flames_off(fire, spot, vec2(-form.x, limb + form.x), form.x, way, tall, 0.14, form.z, TIME);
	vec2 small = flames_off(
		fire, spot, vec2(-form.x, limb + form.x), form.x * 0.9, way, tall * 0.6, 0.05, form.z + 0.43, TIME * 1.21 + 0.4
	);
	vec4 burn = laid_over(inked(great.x, 0.0), inked(small.x, 0.0));

	// What stands takes fire little by little from its foot: no line on the ground.
	float along = way.y < 0.0 ? limb - spot.y : spot.y;

	burn *= mix(smoothstep(0.0, 0.3, along), 1.0, smoothstep(0.3, 0.6, abs(way.x)));
	burn *= off_border(UV) * smoothstep(0.0, 0.3, share);
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
