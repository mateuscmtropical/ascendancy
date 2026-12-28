shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The wave a shot pushes out across its way as it lands (ShotBloom): a thin bright front torn into
// lengths, with the light it drags behind it. It opens fast and slows.

uniform vec3 tint : source_color = vec3(1.0, 0.75, 0.4);
uniform float energy = 1.9;

instance uniform float age : hint_range(0.0, 1.0) = 0.0;
instance uniform float turn = 0.0;

void vertex() {
	VERTEX *= mix(0.12, 1.0, 1.0 - pow(1.0 - age, 3.0));
}

void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float far = length(point);
	float angle = atan(point.y, point.x) + turn;
	float torn = sin(angle * 3.0) * 0.5 + sin(angle * 7.0 + 1.7) * 0.3 + sin(angle * 17.0 + 0.6) * 0.2;
	float front = 0.9 + torn * 0.06;
	float thin = mix(0.055, 0.011, age);
	float line = exp(-pow((far - front) / thin, 2.0));
	float drag = smoothstep(front - 0.55, front, far) * step(far, front);
	float combed = 0.35 + 0.65 * pow(abs(sin(angle * 29.0 + torn * 4.0)), 3.0);
	float lengths = smoothstep(-0.55 + age * 0.9, 0.35 + age * 0.9, torn + 0.35);
	float fade = pow(1.0 - age, 1.3) * smoothstep(1.0, 0.96, far);

	ALBEDO = (mix(tint, vec3(1.0), line * 0.4) * line * mix(0.22, 1.0, lengths)
		+ tint * drag * combed * 0.32) * energy * fade;
}
