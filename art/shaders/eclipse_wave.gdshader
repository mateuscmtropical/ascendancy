shader_type spatial;
render_mode blend_premul_alpha, cull_disabled, unshaded, shadows_disabled, fog_disabled, depth_draw_never;

// What a held blow of Eclipse throws (EclipseWave), of the same fire as its sword (black_flames).
// The two cuts are a crescent that runs to the end of its way with its fire torn back: a sheet on
// the very plane of the cut (part 0) and a curtain that burns out of it to each side (parts 1 and
// 2), so that it is seen from any side. The thrust is a lance of fire (part 3) on a sheet that turns
// round its way to face the eye. In metres: x across the blow, z along it.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
// Half the width of the cut, how far it goes, how thick the crescent is and how high its curtain (m).
instance uniform vec4 form = vec4(4.0, 15.0, 0.8, 0.8);
instance uniform int part = 0;
// How far the front is (m) and how much of it all is gone (0..1).
instance uniform float front = 0.0;
instance uniform float gone = 0.0;

// How far behind its fire reaches (m).
instance uniform float tail = 4.0;

varying vec2 spot;
// Which side of the lance is up.
varying float up_side;


// The curve of the front: how far behind its middle it is at x.
float bow(float x) {
	return form.x * 0.55 * pow(abs(x) / form.x, 2.0);
}


void vertex() {
	up_side = 1.0;
	float side = UV.x * 2.0 - 1.0;

	if (part == 0) {
		spot = vec2(side * form.x, UV.y * (form.z + tail));
		VERTEX = vec3(spot.x, 0.0, front - bow(spot.x) - spot.y);
	} else if (part == 3) {
		vec3 axis = MODEL_MATRIX[2].xyz;
		vec3 middle = MODEL_MATRIX[3].xyz + axis * front * 0.6;
		vec3 across = normalize(cross(axis, CAMERA_POSITION_WORLD - middle));

		up_side = across.y < 0.0 ? -1.0 : 1.0;
		spot = vec2(side * 1.5, mix(front + 0.4, max(front - tail, 0.0) - 0.4, UV.y));
		VERTEX = transpose(mat3(MODEL_MATRIX)) * across * spot.x + vec3(0.0, 0.0, spot.y);
	} else {
		float up = 1.0 - UV.y;

		spot = vec2(side * form.x, up);
		VERTEX = vec3(
			spot.x, up * form.w * (part == 1 ? 1.0 : -1.0), front - bow(spot.x) - 0.1 - up * up * form.w * 0.9
		);
	}
}


void fragment() {
	float left = 1.0 - gone;
	float taper = clamp(1.0 - pow(abs(spot.x) / form.x, 2.0), 0.0, 1.0);
	vec4 burn;

	if (part == 0) {
		// A blade of fire, clean in front, that burns backwards.
		float thick = form.z * pow(taper, 0.8) * (0.3 + 0.7 * left);
		float back = (spot.y - thick * 0.6) / max(tail * (0.25 + 0.75 * taper), 0.01);
		float great = fire_at(fire, spot.x / 3.4 + 0.2, back, TIME) + smoothstep(0.2, 0.0, back) * 0.2;
		float small = fire_at(fire, spot.x / 1.7 + 0.7, back * 1.7, TIME * 1.2 + 0.4) + smoothstep(0.2, 0.0, back) * 0.2;
		float solid = smoothstep(thick, thick * 0.55, spot.y) * smoothstep(0.0, 0.03, spot.y);
		float worn = gone * 0.75 + (1.0 - smoothstep(0.0, 0.25, taper)) * 0.5;

		burn = laid_over(inked(great - worn, 0.0), inked(small - worn, 0.0));
		burn = laid_over(burn, inked(solid * 0.9 - worn * 0.9, smoothstep(0.12, 0.0, spot.y) * 2.0 * left));
	} else if (part == 3) {
		float back = max(front - tail, 0.0) + (min(front, tail) - 0.2) * gone;
		float share = clamp((spot.y - back) / max(front - back, 0.01), 0.0, 1.0);
		float half_wide = 0.2 * pow(share, 0.4) * smoothstep(1.0, 0.86, share) * (1.0 - 0.6 * gone);
		vec2 great = flames_off(
			fire, spot, vec2(back, front), half_wide, vec2(0.0, -1.0), 1.5, 0.16, 0.21, TIME * 1.2
		);
		vec2 small = flames_off(
			fire, spot, vec2(back, front), half_wide, vec2(0.0, -1.0), 0.8, 0.12, 0.66, TIME * 1.5
		);
		// And off its back, up, as any fire: here high, there low, and never still.
		float out_of_it = smoothstep(0.1, 0.7, abs(spot.x));
		vec2 bent = spot;

		bent.y += (sin(spot.y * 2.9 + TIME * 5.0) * 0.16 + sin(spot.y * 6.7 - TIME * 7.0 + spot.x * 5.0) * 0.06) * out_of_it;

		vec2 high = flames_off(
			fire, bent, vec2(back, front - 0.3), half_wide * 0.7, normalize(vec2(up_side, -0.5)), 1.15, 0.0, 0.4, TIME
		);

		high.x *= 1.0 - out_of_it * (0.45 + 0.45 * sin(spot.y * 2.1 - TIME * 3.0));

		burn = laid_over(inked(great.x - gone * 0.6, 0.0), inked(small.x - gone * 0.6, 0.0));
		burn = laid_over(inked(high.x - gone * 0.4, high.y * left), burn);
		burn *= off_border(vec2(UV.x, 0.5));
	} else {
		float high = spot.y / (0.2 + 0.8 * sqrt(taper));
		float worn = gone * 0.75 + (1.0 - smoothstep(0.0, 0.2, taper)) * 0.5;
		float great = fire_at(fire, spot.x / (form.w * 1.9) + 0.4, high, TIME) + smoothstep(0.25, 0.0, high) * 0.2;
		float small = fire_at(fire, spot.x / (form.w * 1.1) + 0.1, high * 1.8, TIME * 1.3);

		burn = laid_over(inked(great - worn, 0.0), inked(small - worn, 0.0));
	}

	burn *= smoothstep(0.0, 0.15, left);
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
