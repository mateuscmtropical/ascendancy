shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// A tongue of black fire (BlackFire), as a brush loaded with ink would draw it: solid black that
// swallows the light, long, split at the end where the noise runs out along it, with a thin violet
// burn here and there on its edge. Each strip carries its own phase and width (UV2); the width
// faces the eye, so it stays legible edge-on. COLOR.r: 1 on the strokes that wind round him, drawn
// again and again: ink that runs along the path, in pieces, and never a still ribbon.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float heat : hint_range(0.0, 2.0) = 1.0;

varying float phase;

void vertex() {
	float t = UV.y;
	phase = UV2.x;
	float clock = TIME * (4.2 + fract(phase) * 3.0) + phase;
	float curl = sin(t * 5.0 - clock) + 0.35 * sin(t * 11.0 - clock * 1.65);
	float pulse = sin(clock - t * 5.0);
	vec3 center = VERTEX + NORMAL * (t * (heat - 1.0 + pulse * 0.13) * UV2.y * 2.4);
	center.xz += vec2(sin(phase), cos(phase)) * curl * t * UV2.y * 0.8;
	vec3 axis = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 side = normalize(vec2(-axis.y, axis.x) + vec2(0.001));
	float tongue = smoothstep(0.0, 0.2, t) * pow(1.0 - t, 1.5) * 1.8;
	float run = fract(t * 1.3 - TIME * (0.34 + 0.16 * fract(phase * 1.7)) + phase);
	float stroke = smoothstep(0.0, 0.42, run) * pow(1.0 - run, 0.8) * 1.5;
	float drawn = smoothstep(0.0, 0.16, t) * smoothstep(1.0, 0.55, t) * stroke;
	float width = UV2.y * mix(tongue, drawn, COLOR.r) * (0.94 + 0.12 * pulse + 0.08 * curl);
	vec4 pos = MODELVIEW_MATRIX * vec4(center, 1.0);
	width *= min(heat, 1.0) + max(heat - 1.0, 0.0) * 0.45;
	// Where the stroke comes at the eye it would end in a flat brush: there it thins out.
	width *= smoothstep(0.05, 0.6, length(axis.xy) / max(length(axis), 0.001));
	pos.xy += side * (UV.x * 2.0 - 1.0) * width * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * pos;
}

void fragment() {
	float t = UV.y;
	float side = abs(UV.x * 2.0 - 1.0);
	// Drawn out along the stroke: it splits into hairs, it does not crumble like a rock.
	vec2 run = vec2(UV.x * 0.8 + phase * 0.37, t * 0.42 - TIME * (0.5 + 0.2 * fract(phase)));
	float grain = texture(noise, run).r * 0.7 + texture(noise, run * vec2(2.6, 1.7)).r * 0.3;
	float ink = 1.0 - side - (grain - 0.3) * mix(0.25, 1.6, smoothstep(0.15, 0.95, t));
	float soft = max(fwidth(ink), 0.004);
	float body = smoothstep(-soft, soft, ink);
	float alight = smoothstep(0.5, 0.74, texture(noise, run * 0.8 + vec2(0.31, 0.0)).r);
	float burn = smoothstep(0.24, 0.0, ink) * body * (0.1 + 0.9 * alight);
	float line = smoothstep(max(0.06, soft * 1.6), 0.0, ink) * body * (0.05 + 0.95 * alight);
	vec3 violet = vec3(0.26, 0.03, 0.9);
	vec3 hot = vec3(1.1, 0.42, 2.0);

	ALBEDO = (vec3(0.004, 0.001, 0.01) + violet * burn * 0.42 + hot * line) * body;
	ALPHA = body;
}
