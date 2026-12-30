shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;

// Uma estrela de quatro pontas que abre depressa, gira um pouco e fecha (StrikeGlint).
uniform vec3 tint = vec3(2.6, 1.9, 0.7);
instance uniform float age = 0.0;

void vertex() {
	mat4 to_camera = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * to_camera;
}

void fragment() {
	float turn = age * 0.7;
	vec2 at = (UV - 0.5) * 2.0;
	at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * at;
	float open = smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.45, 1.0, age));
	float reach = max(1.0 - length(at) / max(open, 0.001), 0.0);
	float points = reach * (0.012 / (abs(at.x) + 0.012) + 0.012 / (abs(at.y) + 0.012));
	float core = pow(reach, 5.0) * 1.4;

	ALBEDO = tint * (points + core);
	ALPHA = clamp((points + core) * open, 0.0, 1.0);
}
