shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// O talho que o golpe da armadura viva abre no herói (ArmorStrikes): uma lente fina de luz deitada
// no sentido do corte (o Y da placa), virada para a câmera e puxada um pouco para ela, para o corpo
// não a esconder. Abre de uma ponta à outra e fecha afinando.

uniform vec3 tint : source_color = vec3(0.4, 0.68, 1.0);
uniform float energy = 3.2;
uniform float nearer = 0.5;

instance uniform float age : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - middle);
	vec3 along = MODEL_MATRIX[1].xyz;
	vec3 across = normalize(cross(along, to_eye) + vec3(0.0001));

	across *= length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX
		* vec4(middle + to_eye * nearer + across * VERTEX.x + along * VERTEX.y, 1.0);
}

void fragment() {
	float along = (1.0 - UV.y) * 2.0 - 1.0;
	float beside = abs(UV.x - 0.5) * 2.0;
	float lens = max(1.0 - along * along, 0.0);
	float open = smoothstep(along * 0.5 + 0.4, along * 0.5 + 0.55, age * 7.0);
	float thin = mix(1.0, 0.15, age);
	float core = smoothstep(0.16 * lens * thin, 0.0, beside) * step(0.001, lens);
	float glow = exp(-beside * mix(5.0, 9.0, age)) * lens * lens * 0.5;
	float fade = pow(clamp(1.0 - age, 0.0, 1.0), 1.4) * smoothstep(1.0, 0.8, beside);

	ALBEDO = (mix(tint, vec3(1.0), 0.75) * core + tint * glow) * energy * fade * open;
}
