shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// What who draws Eclipse turns into (BlackSkin), laid over his own body: ink from head to foot, cut
// by a hard white light from the heavens that boils on his edges like strokes of a brush, with his
// eyes burning white. The ink runs over him from where his hands met, and its front burns.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// How far it has run (m) from its heart, a place in the world.
uniform float reached = 0.0;
uniform vec3 heart = vec3(0.0);
// 1 on what burns white whole: the eyes.
uniform float burning : hint_range(0.0, 1.0) = 0.0;
// How much of him the ink hides, and how strong its light is.
uniform float hides : hint_range(0.0, 1.0) = 0.985;
uniform float shine = 1.5;
// Where his fists are, in the world: the light cuts finger from finger there.
uniform vec3 fists[2];
const vec2 FIST = vec2(0.1, 0.17);
const vec3 FIST_GREY = vec3(0.15, 0.15, 0.175);
const vec3 WHITE = vec3(1.0, 0.99, 1.0);
// Strokes are redrawn this many times a second: they jump, as if by hand.
const float DRAWN = 10.0;

varying vec3 place;
varying vec3 way;


void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}


void fragment() {
	vec3 from = place - NODE_POSITION_WORLD;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
	vec3 facing = normalize(way);
	float turn = floor(TIME * DRAWN) * 0.37;
	// Long up and down and thin across, as pulled by a brush.
	float round_him = from.x + from.z * 0.8;
	float stroke = texture(noise, vec2(round_him * 2.6 + turn, from.y * 0.55 + turn * 1.7)).r;
	float hair = texture(noise, vec2(round_him * 9.0 - turn, from.y * 1.3 + turn)).r;
	float brush = stroke * 0.65 + hair * 0.35 - 0.5;
	// Two lights: one high on one side, and a thin one that draws the other.
	float high = dot(facing, normalize(right * -0.62 + vec3(0.0, 0.62, 0.0) + to_eye * 0.18));
	float edge = 1.0 - max(dot(facing, to_eye), 0.0);
	float white = smoothstep(0.74, 0.8, high + brush * 1.9);

	white = max(white, smoothstep(0.8, 0.86, edge * (0.75 + 0.25 * facing.y) + brush * 0.75));
	white = max(white, burning);

	float at_fist = smoothstep(FIST.y, FIST.x, min(distance(place, fists[0]), distance(place, fists[1])));
	float across = dot(facing, normalize(right * 0.55 + vec3(0.0, 0.5, 0.0) + to_eye * 0.3));

	white = max(white, smoothstep(0.7, 0.78, edge * 0.72 + facing.y * 0.24 + brush * 0.3) * at_fist);
	white = max(white, smoothstep(0.86, 0.9, across + brush * 0.5) * at_fist);
	white = max(white, smoothstep(0.52, 0.62, edge + facing.y * 0.12 + brush * 0.2) * at_fist);

	// What the strokes leave of the fist is not flat ink: the round of each finger is seen.
	float round_of = max(dot(facing, normalize(to_eye * 0.75 + right * -0.3 + vec3(0.0, 0.55, 0.0))), 0.0);
	vec3 ink = vec3(0.0015, 0.0015, 0.002) + FIST_GREY * pow(round_of, 3.0) * at_fist;

	float front = reached - distance(place, heart) + brush * 0.22;
	float seen = smoothstep(0.0, 0.03, front);
	float hot = smoothstep(0.07, 0.0, front) * seen * step(reached, 2.4);

	white = max(white, hot);
	ALBEDO = mix(ink, WHITE * shine * (1.0 + burning * 1.6), white);
	ALPHA = seen * mix(hides, 1.0, white);
}
