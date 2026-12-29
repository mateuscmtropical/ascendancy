shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// The sword of Eclipse (EclipseBlade): a katana, but straight, and with nothing solid in it. Fire
// holds the shape: a bound grip, a flat guard, a broad blade and its slanted point, all of it black
// fire that runs from the fist to the point, tongue over tongue, each with its rim alight, and white
// hot along the edge. Great tongues leave both its sides (black_flames), and pale light behind them
// tells the black of the sword from the black of who holds it. What is drawn is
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
const float ASIDE = 1.0;
// Half as wide as the blade is, at the guard and where the point begins.
const float BROAD = 0.053;
const float SLIM = 0.045;
const float GUARD = 0.1;
const float POMMEL = -0.2;
const float POINT = 0.27;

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


float broad_at(float y) {
	return mix(BROAD, SLIM, clamp((y - GUARD) / (drawn - POINT - GUARD), 0.0, 1.0));
}


// How far a point is from the sword, below zero inside it. x grows to the side of the edge.
float sword(vec2 p) {
	// The back runs straight to the end and the edge comes to meet it, a little curved.
	float slant = clamp((p.y - drawn + POINT) / POINT, 0.0, 1.0);
	float half_wide = broad_at(p.y);
	float right = half_wide - 2.0 * half_wide * slant * (0.7 + 0.3 * slant);
	float blade = max(abs(p.x - (right - half_wide) * 0.5) - (right + half_wide) * 0.5, max(GUARD - p.y, p.y - drawn));
	float grip = box(p - vec2(0.0, (POMMEL + GUARD) * 0.5), vec2(0.02, (GUARD - POMMEL) * 0.5), 0.009);
	float guard = box(p - vec2(0.0, GUARD), vec2(0.088, 0.011), 0.008);

	return min(min(blade, grip), guard);
}


// The fire a layer of tongues is: black, its rim alight, so that it shows over what is dark too.
vec4 lit_ink(float thick, float bright) {
	vec4 ink = inked(thick, 0.0);
	float rim = smoothstep(0.05, 0.12, thick) * (1.0 - smoothstep(0.12, 0.3, thick));

	return vec4(ink.rgb + ASH * rim * bright, max(ink.a, rim * min(bright, 1.0)));
}


// How high the tongues of a side stand (0 to 1) where they are this far (m) from it: they are swept
// towards the point as they leave it.
float tongues(float y, float off, float seed, float clock) {
	float at = y - off * 3.2;
	float great = texture(noise, vec2(at * 1.5 - clock * 0.8, seed + clock * 0.13)).r;
	float small = texture(noise, vec2(at * 4.6 - clock * 1.5, seed + 0.37 - clock * 0.21)).r;

	return clamp((great * 0.6 + small * 0.4 - 0.33) * 2.9, 0.0, 1.0);
}


void fragment() {
	float edge = flat_on < 0.0 ? -1.0 : 1.0;
	vec2 way = wind / max(length(wind), 0.001);
	float share = clamp(spot.y / drawn, 0.0, 1.0);
	float is_blade = smoothstep(GUARD, GUARD + 0.02, spot.y);
	float run = texture(noise, vec2(spot.x * 5.0 + 0.2, spot.y * 0.7 - TIME * 1.5)).r * 0.55
		+ texture(noise, vec2(spot.x * 13.0, spot.y * 1.9 - TIME * 2.6)).r * 0.45;
	// Its sides lick, and the shape stays straight.
	float across = spot.x * edge;
	float plain = sword(vec2(across, spot.y));
	float lick = tongues(spot.y, abs(plain), across < 0.0 ? 0.71 : 0.24, TIME);
	float lift = (lick - 0.4) * 0.013 * is_blade * smoothstep(0.03, 0.0, plain);
	float away = plain - lift;
	// Over the hand it burns low.
	float low = (1.0 - smoothstep(GUARD - 0.02, GUARD + 0.2, spot.y)) * smoothstep(0.02, 0.14, abs(spot.x)) * 0.5;
	// Held up, the fire goes up along it and stays close: the blade is what is seen.
	float tall = mix(0.3, 0.62, smoothstep(0.3, 0.6, abs(way.x))) * (1.0 + 0.4 * heat);
	// The air is never even: the tongues bend, and part of the back burns high while another burns low.
	vec2 air = vec2(
		texture(noise, vec2(spot.y * 0.9 + 0.3, spot.x * 1.1 - TIME * 0.5)).r,
		texture(noise, vec2(spot.y * 0.8 - 0.2, spot.x * 1.3 - TIME * 0.42 + 0.5)).r
	) - 0.5;
	float out_of_it = smoothstep(0.03, 0.16, abs(spot.x));
	vec2 bent = spot + air * 0.15 * out_of_it;
	float gust = (texture(noise, vec2(spot.y * 0.55 + 0.7, TIME * 0.21)).r - 0.5) * 2.2 * out_of_it;
	float half_wide = broad_at(spot.y);
	vec2 great = flames_off(fire, bent, vec2(POMMEL, drawn), half_wide, way, tall, 0.0, 0.13, TIME);
	vec2 small = flames_off(fire, bent, vec2(POMMEL, drawn), half_wide, way, tall * 0.7, 0.0, 0.57, TIME * 1.18 + 0.5);

	// The light the fire stands against, uneven as the fire is and gone before the hand.
	float near = max(away, 0.0);
	float light = (exp(-near / 0.022) * 0.4 + exp(-near / 0.07) * 0.16) * (0.4 + 1.1 * run) * (1.0 + 0.6 * heat)
		* smoothstep(GUARD - 0.05, GUARD + 0.12, spot.y) * smoothstep(0.24, 0.1, near);
	vec4 burn = vec4(ASH * light, light * 0.35);

	burn = laid_over(burn, lit_ink(great.x * (1.0 + gust) - low, 0.05));
	burn = laid_over(burn, lit_ink(small.x * (1.0 - gust) - low, 0.1));

	// Tongues that run from the fist to the point leave both its sides, and draw in near the point.
	vec2 along = normalize(vec2(way.x * 0.16, 1.0));
	vec2 length_of = vec2(GUARD, drawn - 0.12);
	float drawn_in = 0.25 * smoothstep(0.7, 1.05, share) * smoothstep(half_wide, half_wide + 0.05, abs(spot.x));
	float licks = flames_round(fire, bent, length_of - vec2(0.0, 0.1), half_wide * 1.15, along, 0.3, 0.24, 0.43, TIME * 1.25 + 0.3);
	float quick = flames_round(fire, spot, length_of, half_wide * 1.1, along, 0.17, 0.2, 0.31, TIME * 1.6);

	burn = laid_over(burn, lit_ink(licks - drawn_in - low, 0.05));
	burn = laid_over(burn, lit_ink(quick - drawn_in - low, 0.12));

	// The blade: black, and fire all through, tongue over tongue with their rims alight.
	float body = smoothstep(0.004, -0.004, away);
	float half_way = half_wide * 2.0;
	float slant = clamp((spot.y - drawn + POINT) / POINT, 0.0, 1.0);
	float brink = half_wide - half_way * slant * (0.7 + 0.3 * slant) - across;
	float back = across + half_wide;
	// Pale fire leaves the edge and runs in over the black, long and thin.
	float high = tongues(spot.y, brink, 0.55, TIME * 1.2) * 0.75;
	float deep = brink / half_way;
	float veins = smoothstep(high, high * 0.55, deep) * exp(-deep * 5.5) * 0.46;
	// The binding of the grip, and the rim of the guard.
	float bound = smoothstep(0.16, 0.08, abs(fract((spot.y + abs(spot.x) * 0.9) / 0.036) - 0.5)) * body
		* smoothstep(GUARD - 0.012, GUARD - 0.02, spot.y);
	float rim = smoothstep(0.005, 0.0, abs(away + 0.004)) * smoothstep(0.024, 0.016, abs(spot.y - GUARD));

	veins *= is_blade * smoothstep(0.0, -0.012, away) * (0.55 + 0.6 * heat);
	burn = laid_over(burn, vec4(ASH * (veins + bound * 0.3 + rim * 0.7), body));

	// White hot along the edge and the slant, broad and licking; the back is a thinner light.
	brink += lift;
	back += lift;

	float fine = max(0.008 + 0.012 * run, fwidth(spot.x) * 1.1);
	float ends = is_blade * smoothstep(drawn + 0.01, drawn - 0.01, spot.y);
	float hot = smoothstep(fine, fine * 0.35, brink) * smoothstep(-0.004, 0.002, brink) * ends;
	float dim = smoothstep(max(0.008, fwidth(spot.x) * 1.2), 0.0, abs(back - 0.005)) * ends * smoothstep(0.2, 0.5, run) * 0.85;

	burn = laid_over(burn, vec4(ASH * dim, dim));
	burn = laid_over(burn, vec4(vec3(1.0, 0.99, 1.0) * hot * (1.15 + 0.8 * heat), hot));
	burn *= off_border(UV);
	ALBEDO = burn.rgb;
	ALPHA = clamp(burn.a, 0.0, 1.0);
}
