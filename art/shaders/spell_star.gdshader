shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A four-pointed star of light facing the camera (StarDart): white in the middle, its colour in the
// rays, thin rays with a soft round glow under them.

instance uniform vec4 tint : source_color = vec4(0.7, 0.6, 1.0, 1.0);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 1.7;
// How much of what is behind it hides: on pale ground light alone would lose its colour.
uniform float cover = 0.92;


void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size,
			INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float turned = TIME * 3.0;
	vec2 spun = mat2(vec2(cos(turned), sin(turned)), vec2(-sin(turned), cos(turned))) * point;
	vec2 far = abs(spun);
	float away = length(point);
	float rays = max(0.0, 1.0 - (far.x * 9.0 + far.y)) + max(0.0, 1.0 - (far.y * 9.0 + far.x));
	float glow = pow(max(1.0 - away, 0.0), 3.0) * 0.55;
	float core = smoothstep(0.24, 0.1, away);
	float light = clamp(rays + glow + core, 0.0, 1.0) * smoothstep(1.0, 0.85, away);

	vec3 deep = pow(tint.rgb, vec3(2.4));

	ALBEDO = mix(deep, vec3(1.0), clamp(core + rays * 0.3, 0.0, 1.0)) * energy * light * fade;
	ALPHA = light * cover * fade;
}
