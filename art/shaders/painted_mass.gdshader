shader_type spatial;
render_mode diffuse_burley;

// The masses painted by vertex (features/wilds/wilds_painted_mesh.gd): the plain shapes of the
// planned places and the houses from the middle distance. The plaster texture gives the brush
// strokes over the vertex colour, projected by the three axes of the piece. COLOR.a below 1 marks a
// window pane: its value is the draw that says whether it is lit at night, with the candle light of
// window_glass.gdshader. night_glow comes from features/sky/day_night_cycle.gd.

global uniform float night_glow;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform float grain_scale = 0.35;
uniform vec3 candle_color : source_color = vec3(1.0, 0.72, 0.38);
uniform float candle_energy : hint_range(0.0, 4.0) = 1.4;
uniform float lit_share : hint_range(0.0, 1.0) = 0.55;

varying vec3 spot;
varying vec3 facing;

void vertex() {
	spot = VERTEX * grain_scale;
	facing = NORMAL;
}

void fragment() {
	vec3 weight = abs(facing) / max(dot(abs(facing), vec3(1.0)), 0.001);
	vec3 strokes = (
		texture(grain, spot.zy).rgb * weight.x
		+ texture(grain, spot.xz).rgb * weight.y
		+ texture(grain, spot.xy).rgb * weight.z
	);
	float is_pane = 1.0 - step(0.97, COLOR.a);
	float is_lit = is_pane * step(COLOR.a, lit_share);

	ALBEDO = COLOR.rgb * strokes;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	EMISSION = candle_color * candle_energy * night_glow * is_lit * mix(0.6, 1.0, COLOR.a / lit_share);
}
