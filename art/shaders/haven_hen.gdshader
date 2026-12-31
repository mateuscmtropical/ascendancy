shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Galinhas dos quintais de Glasshaven (HavenHens). INSTANCE_CUSTOM: r = quanto bica, g = passada
// (radianos), b = qual pena (0 branca, 0,5 ruiva, 1 carijó), a = quanto bate as asas.
// COLOR.a = 1 onde é pena; onde é 0 (crista, bico, pata) vale a cor do próprio vértice.
// UV.x = lado da pata (-1, 1) ou 0; UV.y = quanto é asa.

const vec3 WHITE = vec3(0.82, 0.77, 0.68);
const vec3 RUSSET = vec3(0.42, 0.17, 0.06);
const vec3 SPECKLED = vec3(0.13, 0.09, 0.06);

varying vec3 body;
varying float feather;


void vertex() {
	float neck = smoothstep(0.05, 0.13, VERTEX.z) * step(0.17, VERTEX.y);
	float bow = INSTANCE_CUSTOM.r * 1.75 * neck;
	vec2 arm = VERTEX.yz - vec2(0.22, 0.07);
	float kind = INSTANCE_CUSTOM.b;

	arm = vec2(arm.x * cos(bow) - arm.y * sin(bow), arm.x * sin(bow) + arm.y * cos(bow));
	VERTEX.yz = mix(VERTEX.yz, arm + vec2(0.22, 0.07), step(0.001, neck));
	VERTEX.z += sin(INSTANCE_CUSTOM.g + UV.x * 1.5708) * 0.06 * abs(UV.x) * (0.16 - VERTEX.y) / 0.16;
	// A asa vem para cima recolhida e se abre ao empurrar o ar.
	float phase = TIME * 34.0 + float(INSTANCE_ID);
	float lift = sin(phase);
	float wing = UV.y * INSTANCE_CUSTOM.a;
	VERTEX.x += sign(VERTEX.x) * wing * (0.105 - 0.036 * cos(phase));
	VERTEX.y += wing * (0.078 + 0.105 * lift);
	VERTEX.z -= wing * (0.035 + 0.024 * cos(phase));

	body = mix(WHITE, RUSSET, smoothstep(0.1, 0.5, kind));
	body = mix(body, SPECKLED, smoothstep(0.6, 0.9, kind));
	// A cauda e a ponta das asas mais escuras, o pescoço mais claro.
	body *= mix(0.45, 1.0, smoothstep(-0.2, -0.05, VERTEX.z)) * (1.0 + 0.35 * neck);
	body = mix(COLOR.rgb, body, COLOR.a);
	feather = COLOR.a;
}


void fragment() {
	ALBEDO = body;
	ROUGHNESS = mix(0.55, 0.95, feather);
	SPECULAR = 0.25;
	BACKLIGHT = body * 0.15;
}
