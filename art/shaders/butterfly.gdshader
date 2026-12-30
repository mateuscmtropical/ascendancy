shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_toon;

// Borboletas (ButterflySwarm): cada instância do MultiMesh é uma borboleta com duas asas presas no
// eixo x = 0. O voo vagueia em volta da origem da instância por somas de senos (fase e cor em
// INSTANCE_CUSTOM: rgb = cor da asa, a = sorteio), o corpo vira para onde ela vai e as asas batem.
// À noite o CPU esconde o MultiMesh inteiro.

uniform vec3 edge_color : source_color = vec3(0.17, 0.12, 0.16);
// Metros que ela passeia em volta do ponto de casa e batidas de asa por segundo.
uniform float wander_radius = 2.2;
uniform float flap_rate = 9.0;
// Perto da câmera ela encolhe até sumir: rente à lente virava uma forma chata enorme cruzando a
// tela (relatório de 2026-12-09, A10). Some por inteiro a camera_clearance metros.
uniform float camera_clearance = 3.0;

varying vec3 wing_color;
varying float wing_pick;

vec3 wander_offset(float time, float pick) {
	float speed = 0.35 + pick * 0.25;

	return vec3(
		sin(time * speed + pick * 17.0) + 0.5 * sin(time * speed * 2.3 + pick * 5.0),
		0.35 * sin(time * 1.3 + pick * 9.0) + 0.2 * sin(time * 3.1 + pick * 3.0),
		cos(time * speed * 0.8 + pick * 11.0) + 0.5 * cos(time * speed * 1.9 + pick * 2.0)
	);
}

void vertex() {
	float pick = INSTANCE_CUSTOM.a;
	float time = TIME + pick * 100.0;
	vec3 here = wander_offset(time, pick) * vec3(wander_radius, 1.0, wander_radius);
	vec3 ahead = wander_offset(time + 0.1, pick) * vec3(wander_radius, 1.0, wander_radius);
	vec2 heading = normalize((ahead - here).xz + vec2(0.0001));
	float beat_phase = time * flap_rate * (0.85 + pick * 0.3);
	// Batimento completo em V descendo abaixo do plano do corpo (ref: moth-gloamwing-example).
	float flap = -0.45 + 1.75 * (0.5 + 0.5 * sin(beat_phase));
	float side = sign(VERTEX.x);
	float span = abs(VERTEX.x);
	vec3 wing = vec3(side * span * cos(flap), span * sin(flap) - 0.03 * sin(beat_phase), VERTEX.z);
	mat2 turn = mat2(vec2(heading.y, -heading.x), vec2(heading.x, heading.y));

	wing.xz = turn * wing.xz;
	wing_color = INSTANCE_CUSTOM.rgb;
	wing_pick = pick;
	vec3 world_here = (MODEL_MATRIX * vec4(here, 1.0)).xyz;
	float shrink = smoothstep(
		camera_clearance, camera_clearance + 1.0, distance(world_here, CAMERA_POSITION_WORLD)
	);

	VERTEX = wing * shrink + here;
}

// Asa de cima comprida e pontuda para fora e para a frente, asa de baixo menor e redonda atrás
// (uv.x = 0 no corpo e 1 na ponta da asa, uv.y da frente para trás).
float wing_shape(vec2 uv) {
	vec2 fore_axis = uv - vec2(0.05, 0.42);
	float fore_angle = atan(fore_axis.y, fore_axis.x);
	float fore_reach = 0.95 - 0.55 * smoothstep(-0.9, 0.5, fore_angle);
	float fore = fore_reach - length(fore_axis * vec2(1.0, 1.6));
	float hind = 0.33 - length((uv - vec2(0.3, 0.74)) * vec2(1.05, 1.0));

	return max(fore, hind);
}

void fragment() {
	vec2 wing_uv = vec2(UV.x < 0.5 ? 1.0 - UV.x * 2.0 : UV.x * 2.0 - 1.0, UV.y);
	float shape = wing_shape(wing_uv);
	float border = smoothstep(0.06, 0.02, shape);
	float root_shade = smoothstep(0.45, 0.0, wing_uv.x) * 0.45;
	float spot = smoothstep(0.07, 0.045, length(wing_uv - vec2(0.62, 0.22)));
	float body = step(wing_uv.x, 0.05) * step(0.2, wing_uv.y) * step(wing_uv.y, 0.85);
	vec3 color = mix(wing_color, wing_color * 0.45 + edge_color * 0.2, root_shade);

	if (shape < 0.0 && body < 0.5) {
		discard;
	}

	color = mix(color, edge_color, max(border, body));
	ALBEDO = mix(color, vec3(1.0, 0.97, 0.9), spot * (1.0 - border));
	BACKLIGHT = wing_color * 0.5;
	ROUGHNESS = 1.0;
}
