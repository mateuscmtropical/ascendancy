shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Pombas do largo de Glasshaven (SquareDoves). As asas são o que passa de 8 cm do meio: fechadas
// junto ao corpo no chão, batendo no voo (INSTANCE_CUSTOM.r = 1).

uniform float flap_rate = 17.0;

varying vec3 feathers;


void vertex() {
	float reach = max(abs(VERTEX.x) - 0.07, 0.0);
	float beat = sin(TIME * flap_rate + float(INSTANCE_ID) * 1.7);

	feathers = COLOR.rgb;
	VERTEX.y += reach * beat * 1.1 * INSTANCE_CUSTOM.r - reach * 0.25 * (1.0 - INSTANCE_CUSTOM.r);
	VERTEX.x -= sign(VERTEX.x) * reach * 0.88 * (1.0 - INSTANCE_CUSTOM.r);
	VERTEX.z -= reach * 0.4 * (1.0 - INSTANCE_CUSTOM.r);
}


void fragment() {
	ALBEDO = feathers;
	ROUGHNESS = 1.0;
}
