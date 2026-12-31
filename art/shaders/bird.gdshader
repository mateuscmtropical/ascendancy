shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_toon;

// Aves de uma revoada (BirdFlock): cada instância é uma ave em V (corpo no eixo z, asas em x). As
// asas batem e planam em turnos (cada ave na sua fase, INSTANCE_ID), a ave sobe e desce um pouco
// e oscila de lado dentro da formação.

uniform vec3 feather_color : source_color = vec3(0.2, 0.2, 0.26);
uniform vec3 belly_color : source_color = vec3(0.55, 0.52, 0.5);
uniform float flap_rate = 6.5;

float hash_of(float value) {
	return fract(sin(value * 78.233) * 43758.5453);
}

void vertex() {
	float phase = hash_of(float(INSTANCE_ID) + 1.3) * 6.2832;
	float glide = smoothstep(-0.2, 0.4, sin(TIME * 0.45 + phase));
	// Águia, 28–38 s. A ponta dobra na subida e abre ao descer.
	float stroke = TIME * flap_rate + phase;
	float beat = sin(stroke) * mix(0.04, 0.84, glide) + 0.09;
	float span = abs(VERTEX.x);

	float reach = max(span - 0.05, 0.0);
	VERTEX.x -= sign(VERTEX.x) * reach * (1.0 - cos(beat));
	VERTEX.z += reach * glide * (0.09 + 0.09 * cos(stroke));
	VERTEX.y += reach * sin(beat) + 0.4 * sin(TIME * 0.8 + phase);
	VERTEX.x += 0.6 * sin(TIME * 0.33 + phase * 2.0);
}

void fragment() {
	ALBEDO = FRONT_FACING ? feather_color : belly_color;
	ROUGHNESS = 1.0;
}
