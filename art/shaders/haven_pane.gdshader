shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// The panes of the Great Glasshouse of Glasshaven (tools_src/conservatory_hall.py). UV is in metres
// on the pane: thin iron bars are drawn from it. Close by one sees through; from far away and along
// the glass it closes, so the house stands out over the roofs. At night it glows from inside with
// the tint of each pane. night_glow comes from features/sky/day_night_cycle.gd.

global uniform float night_glow;

uniform vec2 bar_pitch = vec2(0.94, 1.15);
uniform float bar_width = 0.05;
uniform vec3 bar_color : source_color = vec3(0.86, 0.84, 0.76);
uniform float clear_alpha : hint_range(0.0, 1.0) = 0.16;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.62;
uniform float far_alpha : hint_range(0.0, 1.0) = 0.62;
uniform vec2 far_range = vec2(60.0, 420.0);
uniform vec3 inner_light : source_color = vec3(1.0, 0.86, 0.6);
uniform float night_energy : hint_range(0.0, 4.0) = 0.95;

void fragment() {
	vec2 from_bar = abs(fract(UV / bar_pitch + 0.5) - 0.5) * bar_pitch;
	vec2 blur = fwidth(UV);
	vec2 bars = 1.0 - smoothstep(vec2(bar_width * 0.5), vec2(bar_width * 0.5) + blur, from_bar);
	float share = bar_width * (1.0 / bar_pitch.x + 1.0 / bar_pitch.y);
	float bar = mix(max(bars.x, bars.y), share, smoothstep(0.3, 1.2, max(blur.x, blur.y)));
	float facing = abs(dot(NORMAL, VIEW));
	float away = smoothstep(far_range.x, far_range.y, -VERTEX.z);
	float glass = mix(clear_alpha, edge_alpha, pow(1.0 - facing, 2.5));

	glass = max(glass, far_alpha * away);
	ALBEDO = mix(COLOR.rgb * mix(0.55, 0.8, away), bar_color, bar);
	ALPHA = mix(max(glass, night_glow * mix(0.2, 0.4, away)), 1.0, bar);
	ROUGHNESS = mix(0.06, 0.6, bar);
	SPECULAR = 0.6;
	EMISSION = COLOR.rgb * inner_light * night_glow * night_energy * (1.0 - bar) * mix(0.18, 0.8, away);
}
