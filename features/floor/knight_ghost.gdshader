shader_type spatial;
// What is left of the forsworn knight where he sprang from in his storm (KnightGhost): a web of white lightning in the shape
// he had, with nothing between its threads, that is eaten away. age goes from 0 to 1.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float glow = 2.2;
// Cells to the metre.
uniform float cells = 7.5;
instance uniform vec4 power : source_color = vec4(0.68, 0.26, 1.0, 1.0);
instance uniform float age = 0.0;

varying vec3 spot;

vec3 grain(vec3 at) {
	return fract(sin(vec3(dot(at, vec3(127.1, 311.7, 74.7)), dot(at, vec3(269.5, 183.3, 246.1)), dot(at, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
}

// How far a place is from the border between the two cells nearest to it.
float border(vec3 at) {
	vec3 cell = floor(at);
	vec3 inside = fract(at);
	float near = 8.0;
	float next = 8.0;

	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 step_to = vec3(float(x), float(y), float(z));
				float away = length(step_to + grain(cell + step_to) - inside);

				if (away < near) {
					next = near;
					near = away;
				} else if (away < next) {
					next = away;
				}
			}
		}
	}

	return next - near;
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	// it crawls a little: lightning is never still
	vec3 at = spot * cells + vec3(0.0, floor(TIME * 18.0) * 0.07, 0.0);
	float thread = border(at);
	float eaten = grain(floor(spot * 5.0)).x;
	float width = mix(0.13, 0.03, age) * step(age * 1.15, eaten + 0.25);

	ALBEDO = mix(power.rgb, vec3(1.0), smoothstep(width, width * 0.35, thread) * (1.0 - age * 0.6)) * glow;
	ALPHA = step(thread, width);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
