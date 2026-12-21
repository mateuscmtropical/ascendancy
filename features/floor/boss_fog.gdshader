shader_type spatial;
// A névoa que fecha a arena do chefe: duas camadas de fiapos subindo devagar, densa embaixo e
// sumindo no alto, mais fraca de frente para a câmera de perto para não tapar a luta.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 deep_color : source_color = vec3(0.62, 0.66, 0.74);
uniform vec3 bright_color : source_color = vec3(1.0, 0.93, 0.74);
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float around = 18.0;

varying float view_distance;

void vertex() {
	view_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec2 spot = vec2(UV.x * around, UV.y * 1.2);
	float slow = texture(wisps, spot * vec2(0.22, 0.35) + vec2(TIME * 0.008, TIME * 0.035)).r;
	float fast = texture(wisps, spot * vec2(0.5, 0.55) - vec2(TIME * 0.013, -TIME * 0.07)).r;
	float body = smoothstep(0.25, 0.85, slow * 0.65 + fast * 0.5);
	float lift = smoothstep(0.0, 0.75, UV.y);
	float near = smoothstep(1.0, 7.0, view_distance);

	ALBEDO = mix(deep_color, bright_color, body * lift);
	ALPHA = clamp(body * lift * 0.75 + lift * lift * 0.25, 0.0, 0.85) * near * strength;
}
