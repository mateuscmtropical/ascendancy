shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// The sword of Eclipse (EclipseBlade): a katana, but straight, and with nothing solid in it. Fire
// holds the shape: a bound grip, a flat guard, a blade of one width and its slanted point, all of it
// fire that runs from the fist to the point, with ash light in its veins and a white hot edge, alive
// on both sides, and more fire rises off its back (black_flames). What is drawn is
// one sheet that turns round the blade to face the eye. In metres: y from the fist to the point, x
// across.

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float reach = 1.28;
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;
// Which way the fire is blown, in the world: up, and back from where the blade goes.
instance uniform vec3 blown = vec3(0.0, 1.0, 0.0);

const float BELOW = 0.45;
const float ABOVE = 0.6;
const float ASIDE = 0.8;
const float BROAD = 0.031;
const float GUARD = 0.1;
const float POMMEL = -0.2;
const float POINT = 0.17;

varying vec2 spot;
varying vec2 wind;
varying float flat_on;
varying float drawn;


void vertex() {
	vec3 grip = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float share = length(axis);

	axis /= max(share, 0.0001);

	vec3 side = cross(axis, CAMERA_POSITION_WORLD - grip);

	side /= max(length(side), 0.0001);
	drawn = max(reach * share, 0.12);
	spot = vec2((UV.x * 2.0 - 1.0) * ASIDE, mix(-BELOW, drawn + ABOVE, 1.0 - UV.y));
	flat_on = dot(side, normalize(MODEL_MATRIX[0].xyz));
	wind = vec2(dot(blown, side), dot(blown, axis) + 0.12);
	VERTEX = grip + axis * spot.y + side * spot.x;
}


float box(vec2 p, vec2 half_size, float round_by) {
	vec2 q = abs(p) - half_size + round_by;

	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_by;
}


// How far a point is from the sword, below zero inside it. x grows to the side of the edge.
float sword(vec2 p) {
	// The back runs straight to the end and the edge comes to meet it, a little curved.
	float slant = clamp((p.y - drawn + POINT) / POINT, 0.0, 1.0);
	float right = BROAD - 2.0 * BROAD * slant * (0.7 + 0.3 * slant);
	float blade = max(abs(p.x - (right - BROAD) * 0.5) - (right + BROAD) * 0.5, max(GUARD - p.y, p.y - drawn));
	float grip = box(p - vec2(0.0, (POMMEL + GUARD) * 0.5), vec2(0.017, (GUARD - POMMEL) * 0.5), 0.008);
	float guard = box(p - vec2(0.0, GUARD), vec2(0.058, 0.0085), 0.006);

	return min(min(blade, grip), guard);
}


void fragment() {
	float edge = flat_on < 0.0 ? -1.0 : 1.0;
	float away = sword(vec2(spot.x * edge, spot.y));
	vec2 way = wind / max(length(wind), 0.001);
	// Over the hand it burns low.
	float low = (1.0 - smoothstep(GUARD - 0.02, GUARD + 0.24, spot.y)) * smoothstep(0.02, 0.14, abs(spot.x)) * 0.5;
	// Held up, the fire goes up along it and stays close: the blade is what is seen.
	float tall = mix(0.2, 0.34, smoothstep(0.3, 0.6, abs(way.x))) * (1.0 + 0.4 * heat);
	// The air is never even: the tongues bend, and part of the back burns high while another burns low.
	vec2 air = vec2(
		texture(noise, vec2(spot.y * 0.9 + 0.3, spot.x * 1.1 - TIME * 0.5)).r,
		texture(noise, vec2(spot.y * 0.8 - 0.2, spot.x * 1.3 - TIME * 0.42 + 0.5)).r
	) - 0.5;
	float out_of_it = smoothstep(0.0, 0.12, abs(spot.x));
	vec2 bent = spot + air * 0.13 * out_of_it;
	float gust = (texture(noise, vec2(spot.y * 0.55 + 0.7, TIME * 0.21)).r - 0.5) * 2.2 * out_of_it;
	vec2 great = flames_off(fire, bent, vec2(POMMEL, drawn), BROAD, way, tall, 0.0, 0.13, TIME);
	vec2 small = flames_off(fire, bent, vec2(POMMEL, drawn), BROAD, way, tall * 0.7, 0.0, 0.57, TIME * 1.18 + 0.5);
	vec4 burn = laid_over(inked(great.x * (1.0 + gust) - low, great.y), inked(small.x * (1.0 - gust) - low, small.y));

	// The blade is fire too: tongues that run from the fist to the point leave both its sides, great
	// and small, and close on the point. Between them there is air.
	vec2 along = normalize(vec2(way.x * 0.16, 1.0));
	vec2 length_of = vec2(GUARD, drawn - 0.09);
	float licks = flames_round(fire, bent, length_of - vec2(0.0, 0.2), BROAD * 0.8, along, 0.19, 0.27, 0.43, TIME * 1.25 + 0.3);
	float quick = flames_round(fire, spot, length_of, BROAD * 0.85, along, 0.16, 0.2, 0.31, TIME * 1.5);
	float light = flames_round(fire, spot, length_of, BROAD * 0.8, along, 0.1, 0.3, 0.77, TIME * 1.9 + 0.7);
	// They draw in as they near the point: the shape is a sword's, straight and sharp at its end.
	float room = mix(0.085, 0.014, smoothstep(0.35, 1.02, spot.y / drawn));
	float held = smoothstep(room * 0.55, room * 1.35, abs(spot.x)) * 0.5;
	float run = texture(noise, vec2(spot.x * 5.0 + 0.2, spot.y * 0.7 - TIME * 1.5)).r * 0.55
		+ texture(noise, vec2(spot.x * 13.0, spot.y * 1.9 - TIME * 2.6)).r * 0.45;
	float body = smoothstep(0.003, -0.003, away + (run - 0.5) * 0.008);
	float is_blade = smoothstep(GUARD, GUARD + 0.02, spot.y);
	// Not a bar: it runs inside, black over black, with veins of ash light that go to the point.
	float dense = body * mix(1.0, smoothstep(0.24, 0.36, run + smoothstep(0.0, -0.012, away) * 0.1 + 0.03), is_blade);
	float vein = body * smoothstep(0.07, 0.0, abs(run - 0.46)) * is_blade;
	// The edge, from the guard to the point, along the slant too.
	float slant = clamp((spot.y - drawn + POINT) / POINT, 0.0, 1.0);
	float brink = BROAD - 2.0 * BROAD * slant * (0.7 + 0.3 * slant) - spot.x * edge;
	float fine = max(0.0032, fwidth(spot.x) * 0.9);
	float hot = smoothstep(fine * 1.6, fine * 0.5, abs(brink - fine)) * is_blade * step(spot.y, drawn + 0.004);

	hot *= 0.62 + 0.55 * run;
	// The binding of the grip, and the rim of the guard.
	float bound = smoothstep(0.16, 0.08, abs(fract((spot.y + abs(spot.x) * 0.9) / 0.036) - 0.5)) * body
		* smoothstep(GUARD - 0.012, GUARD - 0.02, spot.y);
	float rim = smoothstep(0.004, 0.0, abs(away + 0.003)) * smoothstep(0.02, 0.012, abs(spot.y - GUARD));

	burn = laid_over(burn, inked(licks - held, 0.0));
	burn = laid_over(burn, inked(quick - held, 0.0));
	burn = laid_over(burn, inked(light - held, 0.0));
	burn = laid_over(burn, vec4(ASH * (vein * (0.2 + 0.5 * heat) + bound * 0.3 + rim * 0.55), dense * 0.97));
	burn = laid_over(burn, vec4(vec3(1.0, 0.99, 1.0) * hot * (1.05 + 0.8 * heat), hot));
	burn *= off_border(UV);
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
