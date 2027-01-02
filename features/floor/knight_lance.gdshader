shader_type spatial;
// The blade of light round the great sword of the forsworn knight (KnightLance): the shape of the sword itself, see-through in
// his colour with white edges and white cracks that jump, and the splinters that stream behind it until they fly apart. COLOR.r
// is 0 for these, COLOR.g what tells one from another and CUSTOM0 the middle of each.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float glow = 2.4;
uniform vec3 cells = vec3(5.0, 1.7, 9.0);
instance uniform vec4 power : source_color = vec4(0.68, 0.26, 1.0, 1.0);
instance uniform float strength = 1.0;
// how far apart the splinters are
instance uniform float apart = 0.0;
// How far (m) they get from the line of the blade, and how much they turn on the way (rad).
uniform vec2 flies = vec2(0.5, 2.2);
uniform float turns = 2.6;

varying vec3 spot;
varying vec2 kind;

vec3 grain(vec3 at) {
	return fract(sin(vec3(dot(at, vec3(127.1, 311.7, 74.7)), dot(at, vec3(269.5, 183.3, 246.1)), dot(at, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
}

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

vec3 turned(vec3 arm, vec3 axis, float angle) {
	return arm * cos(angle) + cross(axis, arm) * sin(angle) + axis * dot(axis, arm) * (1.0 - cos(angle));
}

void vertex() {
	spot = VERTEX;
	kind = COLOR.rg;

	if (kind.x < 0.5) {
		float jump = grain(vec3(floor(TIME * 24.0 + kind.y * 9.0), kind.y * 91.0, 3.0)).x;
		vec3 own = grain(vec3(kind.y * 57.0, 5.0, kind.y * 31.0));
		vec3 out_of_line = normalize(vec3(CUSTOM0.x, (own.x - 0.5) * 0.3, CUSTOM0.z) + vec3(1e-4, 0.0, 0.0));
		// fast at first
		float gone = 1.0 - (1.0 - apart) * (1.0 - apart);
		float still = step(apart, 0.0);

		VERTEX.y -= jump * 0.35 * still;
		VERTEX.xz *= mix(1.0, 0.75 + 0.5 * jump, still);
		VERTEX = CUSTOM0.xyz + turned(VERTEX - CUSTOM0.xyz, normalize(own - 0.5), gone * turns * (own.y - 0.5) * 2.0);
		VERTEX += out_of_line * gone * mix(flies.x, flies.y, own.z);
	}
}

void fragment() {
	if (kind.x < 0.5) {
		// they thin down to nothing as they go out
		float side = max(1.0 - abs(UV.x * 2.0 - 1.0) / max(1.0 - apart, 0.02), 0.0);
		float along = max(1.0 - abs(UV.y * 2.0 - 1.0), 0.0);
		float light = side * along;

		ALBEDO = mix(power.rgb, vec3(1.0), smoothstep(0.05, 0.4, light)) * smoothstep(0.0, 0.12, light) * glow * 1.3 * strength;
	} else {
		float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		float crack = border(spot * cells + vec3(0.0, floor(TIME * 14.0) * 0.23, 0.0));
		float white = (1.0 - smoothstep(0.03, 0.11, crack)) * 0.9 + pow(rim, 5.0) * 0.8;

		ALBEDO = (power.rgb * (0.3 + 0.8 * rim * rim + exp(-crack * 5.0) * 0.35) + vec3(white)) * glow * strength;
	}
}
