shader_type spatial;
// Lightning that takes root in the floor where the blade of the forsworn knight falls, or under his prey (KnightRoots): threads
// that fork and run out from one place, white as they come, then of his colour, and embers before they are gone; and the light
// they throw on the floor. NORMAL is the way of the thread, UV.x its side, UV.y how far along itself it is, UV2.x its share of
// the width, UV2.y how far from the middle it is (0 to 1). COLOR.r is 0 for the light on the floor.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform float glow = 3.4;
uniform float halo = 6.0;
uniform float thinnest = 0.0008;
uniform vec3 ember : source_color = vec3(1.0, 0.3, 0.07);
instance uniform vec4 power : source_color = vec4(0.68, 0.26, 1.0, 1.0);
instance uniform float width = 0.05;
// how far out it has got, and how old it is
instance uniform float grown = 1.0;
instance uniform float age = 0.0;
instance uniform float variety = 0.0;
// a triangle they do not go past: how it is turned and how far its sides are from the middle (0: none)
instance uniform vec2 fence = vec2(0.0);

varying float bright;
varying float is_thread;
varying vec2 from_middle;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	is_thread = COLOR.r;
	bright = 1.0;
	from_middle = world.xz - MODEL_MATRIX[3].xz;

	if (is_thread > 0.5) {
		vec3 along = normalize(mat3(MODEL_MATRIX) * NORMAL);
		float wide = width * UV2.x * (1.0 - 0.75 * UV.y) * (1.0 - 0.55 * age);
		float least = length(CAMERA_POSITION_WORLD - world) * thinnest;

		bright = min(wide / least, 1.0);
		world += normalize(cross(along, vec3(0.0, 1.0, 0.0)) + vec3(1e-5, 0.0, 0.0)) * (UV.x - 0.5) * max(wide, least) * halo;
	}

	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

float inside_fence() {
	float farthest = -1e6;

	for (int side = 0; side < 3; side++) {
		float turn = fence.x + float(side) * TAU / 3.0;

		farthest = max(farthest, dot(from_middle, vec2(sin(turn), cos(turn))));
	}

	return fence.y > 0.0 ? 1.0 - smoothstep(fence.y - 0.12, fence.y, farthest) : 1.0;
}

void fragment() {
	// the thin threads cool first, and the thick ones last
	float cool = min(age * mix(2.4, 1.0, smoothstep(0.05, 0.8, UV2.x) * is_thread + 1.0 - is_thread), 1.0);
	float left = 1.0 - age;
	float hot = pow(1.0 - cool, 3.0);
	vec3 tone = mix(power.rgb, ember, smoothstep(0.36, 0.78, cool));

	if (is_thread > 0.5) {
		float middle = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);
		float core = smoothstep(1.0 - 1.8 / halo, 1.0 - 0.5 / halo, middle);
		float around = pow(middle, 2.4);
		float is_out = 1.0 - smoothstep(grown - 0.02, grown, UV2.y);
		// the end that runs burns white
		float runs = smoothstep(grown - 0.16, grown, UV2.y) * step(grown, 0.999);
		float gutters = 0.84 + 0.16 * sin(TIME * 47.0 + UV2.y * 29.0 + variety * 40.0);
		float white = clamp(hot * 0.9 + runs * 0.8, 0.0, 0.9);

		// it dies from its ends
		is_out *= 1.0 - smoothstep(left * 1.7 - 0.25, left * 1.7, UV2.y);
		ALBEDO = (mix(tone, vec3(1.0), white) * core + tone * around * (0.16 + 0.4 * hot)) * glow * bright * is_out * gutters * (0.3 + 0.7 * left) * inside_fence();
	} else {
		float far = length(UV * 2.0 - 1.0);
		float light = pow(max(1.0 - far / max(grown, 0.05), 0.0), 2.0);

		ALBEDO = power.rgb * light * hot * glow * 0.3 * inside_fence();
	}
}
