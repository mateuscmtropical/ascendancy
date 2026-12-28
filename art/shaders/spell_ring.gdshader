shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The ring a starter spell opens (SpellBurst facing the camera, ChargeSigns lying on the ground): a
// thin edge of light with a soft wash inside, broken into arcs as it fades.

instance uniform vec4 tint : source_color = vec4(0.7, 0.6, 1.0, 1.0);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
// 1: lies where the mesh lies; 0: turns to the camera.
instance uniform float is_flat : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 1.6;
uniform float cover = 0.9;


void vertex() {
	if (is_flat < 0.5) {
		float size = length(MODEL_MATRIX[0].xyz);

		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size,
				INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	}
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float away = length(point);
	float turn = atan(point.y, point.x);
	float edge = smoothstep(0.80, 0.93, away) * smoothstep(1.0, 0.95, away);
	float wash = smoothstep(0.3, 0.95, away) * smoothstep(1.0, 0.9, away) * 0.22;
	float arcs = 0.55 + 0.45 * sin(turn * 5.0 + TIME * 4.0) * sin(turn * 3.0 - TIME * 2.5);
	float light = (edge * mix(arcs, 1.0, fade) + wash) * fade;

	ALBEDO = mix(pow(tint.rgb, vec3(2.4)), vec3(1.0), edge * edge * 0.25) * energy * light;
	ALPHA = light * cover;
}
