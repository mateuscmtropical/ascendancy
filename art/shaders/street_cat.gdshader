shader_type spatial;

// O pelo dos gatos de Glasshaven (StreetCat). Cor do vértice (tools_src/build_street_cat.py):
// r = quanto é listra, g = quanto é branco, b = quão aberto é o lugar, a = 1 no corpo, caindo até 0
// na ponta do rabo, que balança.

uniform vec3 coat : source_color = vec3(0.72, 0.42, 0.18);
uniform vec3 stripe : source_color = vec3(0.4, 0.19, 0.07);
uniform vec3 white : source_color = vec3(0.93, 0.89, 0.82);
// Metros que a ponta do rabo anda, e quantas idas por segundo.
uniform float sway = 0.035;
uniform float sway_rate = 0.23;
// O corpo enche um pouco quando ele respira.
uniform float breath = 0.004;

varying vec3 spot;

float grain(vec3 at) {
	return fract(sin(dot(floor(at), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	float tail = 1.0 - COLOR.a;
	float beat = TIME * sway_rate * TAU;

	spot = VERTEX;
	VERTEX.x += sin(beat - tail * 2.2) * sway * tail * tail;
	VERTEX.y += max(0.0, sin(beat * 2.0 - tail * 3.0)) * sway * 0.7 * tail * tail * tail;
	VERTEX += NORMAL * breath * (0.5 + 0.5 * sin(TIME * 1.7)) * COLOR.a * smoothstep(0.05, 0.12, VERTEX.y);
}

void fragment() {
	vec3 fur = mix(mix(coat, stripe, COLOR.r), white, COLOR.g);
	float hair = grain(spot * vec3(700.0, 260.0, 260.0));
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	ALBEDO = fur * (0.86 + 0.22 * hair) * mix(0.55, 1.0, COLOR.b) + fur * edge * 0.35;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	AO = COLOR.b;
}
