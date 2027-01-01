shader_type spatial;
// The blade of light round the great sword of the forsworn knight (KnightLance): the shape of the sword itself, see-through in
// his colour with white edges and white cracks that jump, and the splinters that stream behind it. COLOR.r is 0 for these, and
// COLOR.g what tells one from another.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float glow = 2.4;
uniform vec3 cells = vec3(5.0, 1.7, 9.0);
instance uniform vec4 power : source_color = vec4(0.68, 0.26, 1.0, 1.0);
instance uniform float strength = 1.0;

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

void vertex() {
	spot = VERTEX;
	kind = COLOR.rg;

	if (kind.x < 0.5) {
		float jump = grain(vec3(floor(TIME * 24.0 + kind.y * 9.0), kind.y * 91.0, 3.0)).x;

		VERTEX.y -= jump * 0.35;
		VERTEX.xz *= 0.75 + 0.5 * jump;
	}
}

void fragment() {
	if (kind.x < 0.5) {
		float side = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);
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
