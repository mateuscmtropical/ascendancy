shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_toon;

// Folha ou pétala caindo (LeafFall): cada partícula é um quadrado que rodopia em volta de dois eixos
// (a fase sai do INSTANCE_ID, então cada folha gira diferente) e recorta a forma de folha pontuda
// com nervura. Cor da clara para a escura ao longo da folha, mais um sorteio por folha.

uniform vec3 light_color : source_color = vec3(0.62, 0.83, 0.44);
uniform vec3 dark_color : source_color = vec3(0.25, 0.54, 0.31);
// Voltas por segundo do rodopio e quanto a folha balança de lado (radianos).
uniform float spin_speed = 0.9;
uniform float sway_angle = 1.1;
// Rente à lente uma pétala de 10 cm cobre a tela como uma forma chata (relatório de 2026-12-09,
// A10): encolhe e some por inteiro a camera_clearance metros, como a borboleta.
uniform float camera_clearance = 2.0;

varying float leaf_pick;

float hash_of(float value) {
	return fract(sin(value * 91.345) * 47453.5453);
}

mat3 tumble_rotation(float phase) {
	float spin = TIME * spin_speed * 6.2832 * (0.6 + hash_of(phase)) + phase * 6.2832;
	float sway = sin(TIME * 1.7 + phase * 11.0) * sway_angle;
	mat3 around_y = mat3(
		vec3(cos(spin), 0.0, -sin(spin)), vec3(0.0, 1.0, 0.0), vec3(sin(spin), 0.0, cos(spin))
	);
	mat3 around_x = mat3(
		vec3(1.0, 0.0, 0.0), vec3(0.0, cos(sway), sin(sway)), vec3(0.0, -sin(sway), cos(sway))
	);

	return around_y * around_x;
}

void vertex() {
	float phase = hash_of(float(INSTANCE_ID) + 0.37);
	mat3 rotation = tumble_rotation(phase);

	leaf_pick = hash_of(float(INSTANCE_ID) + 7.1);
	VERTEX = rotation * VERTEX * smoothstep(
		camera_clearance,
		camera_clearance + 1.0,
		distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD)
	);
	NORMAL = rotation * NORMAL;
}

float leaf_shape(vec2 uv) {
	vec2 centered = uv * 2.0 - 1.0;
	float half_width = (1.0 - centered.x * centered.x) * 0.95;

	return half_width - abs(centered.y);
}

void fragment() {
	float shape = leaf_shape(UV);
	float vein = smoothstep(0.06, 0.0, abs(UV.y - 0.5)) * step(0.08, UV.x);
	vec3 color = mix(light_color, dark_color, UV.x * 0.7 + leaf_pick * 0.3);

	if (shape < 0.0) {
		discard;
	}

	ALBEDO = mix(color, dark_color * 0.75, vein * 0.5);
	BACKLIGHT = light_color * 0.45;
	ROUGHNESS = 1.0;
}
