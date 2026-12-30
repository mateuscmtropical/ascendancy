shader_type spatial;
render_mode cull_disabled, specular_disabled, skip_vertex_transform;

// Abelhas (FarmBees): cada instância é um quadradinho de frente para a câmera. INSTANCE_CUSTOM traz
// a casa do voo (xyz, no espaço do enxame) e o sorteio (a). Com anger em 0 cada uma vai e vem da
// casa; em 1 todas giram apertadas em volta da origem do nó, que o CPU leva atrás do herói.

uniform float anger : hint_range(0.0, 1.0) = 0.0;
// Metros que ela vai e vem da casa, e o raio do enxame zangado.
uniform float wander = 1.5;
uniform float swarm_radius = 0.75;

varying float pick;

vec3 course(float time, float draw) {
	float speed = 0.7 + draw * 0.8;

	return vec3(
		sin(time * speed + draw * 17.0) + 0.3 * sin(time * speed * 4.7 + draw * 5.0),
		0.4 * sin(time * 1.9 + draw * 9.0) + 0.12 * sin(time * 9.0 + draw * 3.0),
		cos(time * speed * 0.8 + draw * 11.0) + 0.3 * cos(time * speed * 3.9 + draw * 2.0)
	);
}

void vertex() {
	pick = INSTANCE_CUSTOM.a;
	float time = TIME + pick * 100.0;
	vec3 calm = INSTANCE_CUSTOM.xyz + course(time, pick) * wander;
	vec3 cross_course = course(time * 4.0, pick);
	vec3 angry = cross_course * swarm_radius * vec3(1.0, 1.6, 1.0);
	vec3 here = mix(calm, angry, smoothstep(0.0, 1.0, anger));
	float tilt = sin(time * 3.0 + pick * 30.0) * 0.5;
	mat2 turn = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt)));

	VERTEX = (VIEW_MATRIX * (MODEL_MATRIX * vec4(here, 1.0))).xyz + vec3(turn * VERTEX.xy, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.3, 0.0)).xyz);
}

// Corpo listrado deitado, e duas asas claras que tremem em cima dele.
void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float body = length((at - vec2(0.0, 0.25)) * vec2(1.25, 2.3));
	float beat = 0.75 + 0.25 * sin(TIME * 90.0 + pick * 40.0);
	float wings = min(
		length((at - vec2(-0.12, -0.35)) * vec2(3.0, 1.7 / beat)),
		length((at - vec2(0.25, -0.3)) * vec2(2.8, 1.9 / beat))
	);
	float stripe = step(0.0, sin(at.x * 11.0 + 0.6));
	vec3 color = mix(vec3(0.07, 0.045, 0.03), vec3(0.85, 0.5, 0.08), stripe * step(-0.55, at.x));

	if (body > 0.95 && wings > 0.95) {
		discard;
	}

	ALBEDO = body <= 0.95 ? color : vec3(0.8, 0.84, 0.88);
	BACKLIGHT = ALBEDO * 0.4;
	ROUGHNESS = 1.0;
}
