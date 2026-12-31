shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Novelo da fumaça escura em que a assassina viva some (ShadowVeil): quad virado para a câmera,
// roído por ruído do lado de fora para dentro conforme envelhece, com a beira fria acesa no começo.
// O ângulo sorteado da partícula serve de semente e de giro.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.012, 0.016, 0.032);
uniform vec3 edge : source_color = vec3(0.2, 0.42, 1.0);
uniform float edge_energy = 0.9;

varying float life;
varying float seed;
varying vec4 tint;


void vertex() {
	mat4 facing_camera = mat4(
			normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]) * length(MODEL_MATRIX[2]),
			MODEL_MATRIX[3]);

	life = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.x;
	tint = COLOR;
	MODELVIEW_MATRIX = VIEW_MATRIX * facing_camera;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	float turn = seed + life * (fract(seed * 5.3) - 0.5) * 2.4;
	vec2 centered = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (UV - 0.5);
	float coarse = texture(noise_texture, centered * 0.6 + vec2(seed * 0.37, seed * 0.71)).r;
	float fine = texture(noise_texture, centered * 1.7 + vec2(seed * 0.13, life * 0.35)).r;
	float body = 1.0 - length(centered) * 2.0;

	body -= (coarse * 0.8 + fine * 0.45) * (0.45 + life * 0.75) - 0.2;

	float alpha = smoothstep(0.02, 0.32, body);
	float rim = alpha * (1.0 - smoothstep(0.1, 0.45, body)) * (1.0 - life);

	if (alpha <= 0.002) {
		discard;
	}

	ALBEDO = mix(deep, edge * edge_energy, rim * rim);
	ALPHA = alpha * tint.a;
}
