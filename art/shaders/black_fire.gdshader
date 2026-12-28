shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// The great strokes of black fire round who holds the sword (BlackInk): each is born at his body,
// runs out along its arc as ink from a loaded brush and is gone; smooth, full in the middle and a
// hair at both ends, and some of them open in a long eye. They stand behind him on a sheet that
// faces the eye. UV.y goes along a stroke, UV2 is its phase and its width (m).

#include "res://art/shaders/black_flames.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;
instance uniform vec3 blown = vec3(0.0, 1.0, 0.0);
// How far behind him the sheet stands (m).
const float BEHIND = 0.42;

varying float phase;


void vertex() {
	float t = UV.y;
	float clock = TIME * (1.1 + fract(UV2.x) * 0.5) + UV2.x;
	vec3 feet = MODEL_MATRIX[3].xyz;
	vec3 to_eye = (CAMERA_POSITION_WORLD - feet) * vec3(1.0, 0.0, 1.0);
	float open = 0.8 + 0.2 * heat;

	to_eye /= max(length(to_eye), 0.0001);

	vec3 right = vec3(to_eye.z, 0.0, -to_eye.x);
	vec3 local = (inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize((inverse(MODEL_MATRIX) * vec4(NORMAL, 0.0)).xyz);
	vec2 across = vec2(-along.y, along.x);

	phase = UV2.x;
	// Long waves that travel out along it and grow with it.
	local.xy += across * (sin(t * 4.4 - clock * 2.0) * 0.12 + sin(t * 7.5 - clock * 2.7) * 0.035) * t;
	local.xy += across * (UV.x * 2.0 - 1.0) * UV2.y * (0.8 + 0.3 * heat);
	VERTEX = feet + (right * local.x + vec3(0.0, local.y, 0.0)) * open - to_eye * (BEHIND + local.z);
	// The far end stays behind when he moves.
	VERTEX += (blown - vec3(0.0, 1.0, 0.0)) * t * t * 0.9;
}


void fragment() {
	float t = UV.y;
	float side = UV.x * 2.0 - 1.0;
	// The piece of the arc that is burning now, from its tail (0) to its head (1).
	float run = fract(TIME * (0.2 + 0.08 * fract(phase * 1.7)) + phase * 0.618) * 2.1;
	float at = clamp(1.0 - (run - t), 0.0, 1.0) * step(t, run);
	float wide = pow(sin(3.1416 * at), 1.4) * pow(clamp(sin(3.1416 * clamp(t, 0.0, 1.0)), 0.0, 1.0), 0.7);
	float sway = (texture(noise, vec2(phase, t * 0.7 - TIME * 0.12)).r - 0.5) * 0.4;
	float ink = wide * (0.92 - abs(sway)) - abs(side + sway * wide);
	// The eye: long, off the middle, and only in every other stroke.
	float slit = 1.0 - pow((t - 0.62) / 0.17, 2.0);

	ink = min(ink, abs(side + sway * wide + 0.08) + 0.05 - slit * 0.35 * wide * step(0.5, fract(phase * 0.4)));
	ink -= (1.0 - min(heat * 1.4, 1.0)) * 0.9;

	float soft = clamp(fwidth(ink), 0.001, 0.4);
	float black = smoothstep(-soft, soft, ink) * smoothstep(0.0, 0.12, wide);

	ALBEDO = ASH * (1.0 - smoothstep(0.0, 0.25, ink)) * 0.005 * black;
	ALPHA = black;
}
