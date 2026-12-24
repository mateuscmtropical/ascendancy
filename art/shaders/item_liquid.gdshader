shader_type spatial;
// A brew seen through its bottle: dark at the bottom, clear near the surface, lit from inside on the side away from the
// light as thick liquids are, a pale line where it meets the air and bubbles rising in it.

uniform vec3 deep : source_color = vec3(0.3, 0.0, 0.02);
uniform vec3 clear : source_color = vec3(0.9, 0.1, 0.1);
uniform vec3 foam : source_color = vec3(1.0, 0.75, 0.6);
uniform float glow : hint_range(0.0, 2.0) = 0.35;
uniform float bubbles : hint_range(0.0, 1.0) = 0.5;
/** Height of the bottom and of the surface, in metres from the middle of the bottle. */
uniform float bottom = -0.108;
uniform float surface = 0.0145;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

vec3 dice(vec3 cell) {
	return fract(sin(vec3(
		dot(cell, vec3(127.1, 311.7, 74.7)),
		dot(cell, vec3(269.5, 183.3, 246.1)),
		dot(cell, vec3(113.5, 271.9, 124.6))
	)) * 43758.5453);
}

float ring_of_bubbles(vec3 place) {
	vec3 cell = floor(place);
	float shine = 0.0;

	for (int index = 0; index < 27; index++) {
		vec3 beside = cell + vec3(float(index % 3), float(index / 3 % 3), float(index / 9)) - 1.0;
		vec3 roll = dice(beside);
		float size = mix(0.1, 0.3, roll.x * roll.x);
		float away = length(place - beside - 0.3 - roll * 0.4);

		shine = max(shine, step(roll.z, bubbles) * smoothstep(size * 0.62, size * 0.9, away) * (1.0 - smoothstep(size * 0.94, size * 1.06, away)));
	}

	return shine;
}

void fragment() {
	float height = clamp((spot.y - bottom) / (surface - bottom), 0.0, 1.0);
	float edge = pow(1.0 - clamp(NORMAL.z, 0.0, 1.0), 2.0);
	float through = smoothstep(-0.2, 0.95, dot(NORMAL.xy, normalize(vec2(0.55, -0.62))));
	vec3 color = mix(deep, clear, smoothstep(0.0, 1.0, height * 0.7 + through * 0.6));
	float line = smoothstep(0.93, 0.985, height);

	color = mix(color, foam, line * 0.75);
	color = mix(color, deep, edge * 0.45 * (1.0 - through));
	color = mix(color, foam, ring_of_bubbles(spot * 62.0) * 0.6);
	ALBEDO = color * 0.75;
	EMISSION = color * (glow + through * 0.35);
	ROUGHNESS = 0.25;
	SPECULAR = 0.35;
}
