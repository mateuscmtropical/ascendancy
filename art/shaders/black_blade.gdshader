shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// The sword of Eclipse (EclipseBlade): a katana, but straight, and with nothing solid in it. Fire
// holds the shape: a grip, a small round guard, a thin blade of one width and its slanted point; it
// runs through it from the fist to the point and rises off its back (black_flames). What is drawn is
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
const float BROAD = 0.021;
const float GUARD = 0.085;
const float POMMEL = -0.19;
const float POINT = 0.08;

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
	float guard = box(p - vec2(0.0, GUARD), vec2(0.037, 0.007), 0.007);
	float grip = box(p - vec2(0.0, (POMMEL + GUARD) * 0.5), vec2(0.0145, (GUARD - POMMEL) * 0.5), 0.008);

	return min(blade, min(guard, grip));
}


void fragment() {
	float edge = flat_on < 0.0 ? -1.0 : 1.0;
	float away = sword(vec2(spot.x * edge, spot.y));
	vec2 way = wind / max(length(wind), 0.001);
	// Over the hand it burns low.
	float low = (1.0 - smoothstep(GUARD - 0.02, GUARD + 0.24, spot.y)) * smoothstep(0.02, 0.14, abs(spot.x)) * 0.5;
	// Held up, the fire goes up along it and stays close: the blade is what is seen.
	float tall = mix(0.4, 0.6, smoothstep(0.3, 0.6, abs(way.x))) * (1.0 + 0.4 * heat);
	vec2 great = flames_off(fire, spot, vec2(POMMEL, drawn), BROAD, way, tall, 0.0, 0.13, TIME);
	vec2 small = flames_off(fire, spot, vec2(POMMEL, drawn), BROAD, way, tall * 0.55, 0.0, 0.57, TIME * 1.18 + 0.5);
	// Low and close along all of it: no stretch of the back is ever bare.
	vec2 close = flames_off(fire, spot, vec2(POMMEL, drawn), BROAD, way, tall * 0.3, 0.0, 0.81, TIME * 0.8 + 0.2);
	vec4 burn = laid_over(inked(great.x - low, great.y), inked(small.x - low, small.y));

	burn = laid_over(burn, inked(close.x - low, close.y));

	// The blade: the same fire, that runs along it. Its edge trembles by a hair and is soft.
	float run = texture(noise, vec2(spot.x * 4.0 + 0.2, spot.y * 0.8 - TIME * 1.5)).r * 0.6
		+ texture(noise, vec2(spot.x * 10.0, spot.y * 2.2 - TIME * 2.4)).r * 0.4;
	float soft = max(fwidth(away), 0.0011);
	float body = smoothstep(soft, -soft, away + (run - 0.5) * 0.004);
	float hot = smoothstep(0.5, 0.78, run);

	burn = laid_over(burn, vec4(ASH * hot * (0.05 + 0.09 * heat) * body, body));
	burn *= off_border(UV);
	ALBEDO = burn.rgb;
	ALPHA = burn.a;
}
