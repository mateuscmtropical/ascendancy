shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// The towns seen from outside the loaded chunks (features/wilds/town_skyline.gd): vertex colour,
// and on the house walls (COLOR.a) a grid of windows by UV in metres, some of them lit at night.
// Past the distance where a window is smaller than a pixel only its average remains.
// night_glow comes from features/sky/day_night_cycle.gd.

global uniform float night_glow;

uniform vec2 window_pitch = vec2(2.6, 2.9);
uniform vec2 window_share = vec2(0.36, 0.42);
uniform vec3 pane_color : source_color = vec3(0.2, 0.27, 0.36);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.66, 0.3);
uniform float lamp_energy = 1.4;
uniform float far_energy = 2.0;
uniform float lit_share = 0.55;

float hash(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * 0.1031);

	mixed += dot(mixed, mixed.yzx + 33.33);

	return fract((mixed.x + mixed.y) * mixed.z);
}

void fragment() {
	vec2 at = UV / window_pitch;
	vec2 from_middle = abs(fract(at) - 0.5) * 2.0;
	vec2 blur = fwidth(at);
	float whole = 1.0 - smoothstep(0.25, 0.7, max(blur.x, blur.y));
	float average = window_share.x * window_share.y;
	float pane = step(from_middle.x, window_share.x) * step(from_middle.y, window_share.y);
	float lit = step(hash(floor(at)), lit_share);
	float shown = mix(average, pane, whole) * COLOR.a;

	ALBEDO = mix(COLOR.rgb, pane_color, shown);
	ROUGHNESS = 0.95;
	EMISSION = lamp_color * mix(far_energy, lamp_energy, whole) * night_glow * shown * mix(lit_share, lit, whole);
}
