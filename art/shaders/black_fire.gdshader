shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_opaque;

// Each strip carries its own phase and width. The spine moves in object space, the
// width faces the eye so the flame stays legible when the carrier turns edge-on.
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;
varying float phase;

void vertex() {
	float t = UV.y;
	phase = UV2.x;
	float clock = TIME * (5.5 + fract(phase) * 4.0) + phase;
	float curl = sin(t * 8.0 - clock) + 0.37 * sin(t * 15.0 - clock * 1.65);
	float pulse = sin(clock - t * 5.0);
	vec3 center = VERTEX + NORMAL * (t * (heat - 1.0 + pulse * 0.13) * UV2.y * 2.4);
	center.xz += vec2(sin(phase), cos(phase)) * curl * t * UV2.y * 0.85;
	vec3 axis = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 side = normalize(vec2(-axis.y, axis.x) + vec2(0.001));
	float width = UV2.y * (1.0 - t) * (0.87 + 0.23 * pulse + 0.14 * curl);
	vec4 pos = MODELVIEW_MATRIX * vec4(center, 1.0);
	pos.xy += side * (UV.x * 2.0 - 1.0) * width * heat * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * pos;
}

void fragment() {
	float t = UV.y;
	float side = UV.x * 2.0 - 1.0;
	float wave = t * 11.0 - TIME * 8.0 + phase;
	float ridge = abs(side + 0.1 * sin(wave * 2.4));
	float edge = ridge + t * 0.22 + 0.09 * sin(wave);
	float holes = sin(t * 23.0 - TIME * 13.0 + phase + side * 4.0);
	if (edge > 1.0 || (t > 0.48 && holes > 1.7 - t)) {
		discard;
	}
	vec3 ink = vec3(0.001, 0.0004, 0.003);
	vec3 violet = vec3(0.15, 0.009, 0.32);
	vec3 rim = vec3(1.7, 0.24, 1.05);
	vec3 flame = mix(ink, violet, smoothstep(0.58, 0.93, edge));
	ALBEDO = mix(flame, rim, smoothstep(0.89, 1.0, edge) * (0.48 + 0.45 * sin(wave)));
}
