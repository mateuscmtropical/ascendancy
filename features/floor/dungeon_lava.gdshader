shader_type spatial;
render_mode cull_back, shadows_disabled;
// Lava da masmorra: crosta escura rachada que anda devagar, com o lume nas rachas. O desenho sai da
// posição no mundo, então dois lagos encostados não mostram emenda.

uniform vec3 crust_color : source_color = vec3(0.05, 0.025, 0.02);
uniform vec3 deep_color : source_color = vec3(0.75, 0.09, 0.01);
uniform vec3 hot_color : source_color = vec3(1.0, 0.5, 0.1);
uniform float glow = 2.6;
uniform float cell_meters = 2.6;
uniform float flow = 0.05;

varying vec2 ground;

vec2 random_point(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
}

// Quanto o ponto está longe da racha mais perto (0 na racha).
float crack_distance(vec2 point) {
	vec2 cell = floor(point);
	vec2 inside = fract(point);
	float nearest = 8.0;
	float second = 8.0;

	for (int index = 0; index < 9; index++) {
		vec2 step_to = vec2(float(index % 3 - 1), float(index / 3 - 1));
		vec2 seed = random_point(cell + step_to);
		vec2 spot = step_to + 0.5 + 0.4 * sin(TIME * 0.25 + 6.28 * seed);
		float away = length(spot - inside);

		second = min(second, max(away, nearest));
		nearest = min(nearest, away);
	}

	return second - nearest;
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 point = ground / cell_meters + vec2(TIME * flow, TIME * flow * 0.6);
	float heat = 1.0 - smoothstep(0.02, 0.32, crack_distance(point));
	float vein = 1.0 - smoothstep(0.0, 0.08, crack_distance(point));

	ALBEDO = mix(crust_color, deep_color, heat);
	ROUGHNESS = 0.9;
	EMISSION = (deep_color * heat + hot_color * vein) * glow;
}
