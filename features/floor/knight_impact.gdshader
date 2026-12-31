shader_type spatial;
// The floor where the great sword of the forsworn knight falls (KnightImpact): white for an instant, needles of light and
// thin rings that run away from the point, and a crack ahead of him that goes on glowing and is the last to go out.
// progress goes from 0 to 1; the blast takes the first part of it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float glow = 3.0;
instance uniform vec4 power : source_color = vec4(0.2, 0.55, 1.0, 1.0);
instance uniform float progress = 0.0;
instance uniform float variety = 0.0;
// how strong the crack is: a lighter blow leaves none
instance uniform float split = 1.0;

const float BLAST = 0.3;
const float NEEDLES = 46.0;
const int JOINTS = 10;

float chance(float at) {
	return fract(sin(at * 91.7 + variety * 17.3) * 43758.5453);
}

// How far a place is from the line between two others.
float away(vec2 at, vec2 from, vec2 to) {
	vec2 way = to - from;

	return length(at - from - way * clamp(dot(at - from, way) / dot(way, way), 0.0, 1.0));
}

// The crack: a broken line from just behind the point to as far ahead as it goes, thinner and thinner, and here and there
// a branch that leaves it, bends once and dies.
float crack(vec2 at, float opened) {
	vec2 joint = vec2(0.0, -0.14);
	float near = 1.0;

	for (int index = 0; index < JOINTS; index++) {
		float gone = float(index) / float(JOINTS);
		float left = 1.0 - gone;
		float leans = chance(float(index)) - 0.5;
		float spans = chance(float(index) + 9.0);
		vec2 next = joint + vec2(leans * 0.17, 0.06 + 0.07 * spans);

		if (gone < opened) {
			near = min(near, away(at, joint, next) - 0.007 * left);

			if (index == 0 || spans > 0.3) {
				float side = leans > 0.0 ? -1.0 : 1.0;
				float far = (0.5 + 1.3 * chance(float(index) + 31.0)) * left;
				vec2 bend = joint + vec2(side * (0.05 + 0.07 * spans), 0.02 + 0.09 * abs(leans)) * far;
				vec2 end = bend + vec2(side * (0.03 + 0.09 * abs(leans)), 0.09 * spans - 0.01) * far;

				near = min(near, away(at, joint, bend) - 0.004 * left);
				near = min(near, away(at, bend, end) - 0.0016);
			}
		}

		joint = next;
	}

	return near;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.x, at.y) / TAU + 0.5;
	float blast = clamp(progress / BLAST, 0.0, 1.0);
	float ran = 1.0 - pow(1.0 - blast, 3.0);
	float dies = pow(1.0 - blast, 1.6);
	float white = exp(-far * mix(4.5, 15.0, blast)) * dies * 2.4;

	// needles, each as long as it happens to be
	float place = turn * NEEDLES;
	float reach = mix(0.25, 0.98, pow(chance(floor(place)), 1.6)) * ran;
	float aside = abs(fract(place) - 0.5) * TAU / NEEDLES * far;
	float thin = 0.011 * (1.0 - far / max(reach, 0.001));
	float needle = (1.0 - smoothstep(thin * 0.3, max(thin, 0.0005), aside)) * step(far, reach) * smoothstep(0.02, 0.12, far);

	// rings, the first the farthest
	float rings = 0.0;

	for (int ring = 0; ring < 3; ring++) {
		float radius = ran * (0.95 - 0.24 * float(ring));

		rings += (1.0 - smoothstep(0.0, 0.012 + 0.006 * float(ring), abs(far - radius))) * (0.75 - 0.18 * float(ring));
	}

	rings *= 0.55 + 0.45 * sin(turn * TAU * 5.0 + variety * 6.0 + far * 8.0);

	float heat = pow(1.0 - progress, 1.3);
	float open = smoothstep(0.0, 0.12, progress);
	float gap = crack(at, open);
	float ember = (1.0 - smoothstep(0.0, 0.006, gap)) * heat + exp(-max(gap, 0.0) * 34.0) * heat * heat * 0.4;

	ember *= split * (0.75 + 0.25 * sin(far * 60.0 - TIME * 7.0));

	float light = white + needle * dies * 1.1 + rings * dies * 0.7 + ember;

	light *= 1.0 - smoothstep(0.92, 1.0, far);
	ALBEDO = mix(power.rgb, vec3(1.0), clamp(white * 0.6 + needle * dies * 0.5 + ember * heat - 0.55, 0.0, 0.85)) * glow;
	ALPHA = clamp(light, 0.0, 1.0);
}
