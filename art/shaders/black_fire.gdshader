shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// The long strokes of ink that wind round who holds the black sword (BlackInk): fire that runs
// along a path as ink from a loaded brush. Each one is born at his back, runs out and is gone; its
// edge throws licks backwards, it opens in holes and comes apart in hairs at both ends. The width
// faces the eye. UV.y goes along it, UV2 is its phase and its width (m).

#include "res://art/shaders/black_window.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;
instance uniform float size = 1.0;
instance uniform vec4 body = vec4(0.0);

varying float phase;


void vertex() {
	float t = UV.y;
	float clock = TIME * (2.6 + fract(UV2.x) * 1.4) + UV2.x;
	vec3 centre = VERTEX;

	phase = UV2.x;
	// Waves that travel out along the stroke and grow with it, as a whip.
	centre += vec3(sin(t * 7.0 - clock * 1.7), cos(t * 5.5 - clock * 1.3), cos(t * 6.3 - clock * 1.5))
		* vec3(0.15, 0.17, 0.15) * t * (0.6 + 0.6 * heat);

	vec3 axis = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 spot = (MODELVIEW_MATRIX * vec4(centre, 1.0)).xyz;
	vec2 side = vec2(-axis.y, axis.x) + vec2(0.0001);
	float facing = length(axis.xy) / max(length(axis), 0.0001);

	side /= max(length(side), 0.0001);
	spot.xy += side * (UV.x * 2.0 - 1.0) * UV2.y * smoothstep(0.05, 0.7, facing)
		* (0.6 + 0.4 * heat) * size * length(MODEL_MATRIX[0].xyz);
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(spot, 1.0)).xyz;
}


void fragment() {
	float t = UV.y;
	float side = UV.x * 2.0 - 1.0;
	// Sheared: what tears the edge leans back along the stroke, as flames in the wind.
	float along = t * 1.5 + abs(side) * 0.16;
	vec2 way = vec2(side * 0.13 + phase * 0.37, along - TIME * (0.55 + 0.2 * fract(phase)));
	float broad = texture(noise, way * vec2(1.0, 0.8)).r;
	float fine = texture(noise, way * vec2(3.4, 1.9) + vec2(0.4, 0.1)).r;
	// The piece of the path that is burning now.
	float run = fract(TIME * (0.36 + 0.14 * fract(phase * 1.7)) + phase * 0.618) * 2.0;
	float head = smoothstep(0.0, 0.22, run - t);
	float tail = smoothstep(1.15, 0.4, run - t);
	float seen = black_window(VERTEX, body, VIEW_MATRIX) * min(heat * 1.5, 1.0);
	float ends = head * tail * smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.6, t);
	float ink = mix(0.5, 0.95, smoothstep(0.0, 0.45, t)) - abs(side + (broad - 0.5) * 0.7);

	ink -= (fine * 0.6 + broad * 0.4 - 0.34) * mix(0.7, 1.55, t);
	ink -= (1.0 - ends) * 1.3 + (1.0 - seen) * 1.1;

	float black = smoothstep(0.0, 0.18, ink) * seen;
	float skin = smoothstep(-0.16, 0.02, ink) * smoothstep(0.22, 0.02, ink) * seen;
	float alight = smoothstep(0.42, 0.74, texture(noise, way * 1.3 + vec2(0.31, 0.2)).r);

	skin *= 0.06 + 0.94 * alight * alight;
	ALBEDO = vec3(0.003, 0.001, 0.009) * black + vec3(0.32, 0.05, 1.0) * skin * 0.6;
	ALBEDO += vec3(1.3, 0.5, 2.1) * pow(clamp(skin, 0.0, 1.0), 3.0) * 0.8;
	ALPHA = clamp(max(black, skin * 0.3), 0.0, 1.0);
}
