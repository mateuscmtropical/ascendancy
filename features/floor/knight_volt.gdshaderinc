// The lightning on the blades of the forsworn knight, drawn on a sheet: a broken line along it, with branches that leave it,
// another one every so many frames. Lengths in metres.

const float VOLT_JUMPS = 18.0;
const float VOLT_CELL = 0.42;


float volt_chance(float at) {
	return fract(sin(at * 91.7) * 43758.5453);
}


// Which of its shapes it has now.
float volt_clock(float seed) {
	return mod(floor(TIME * VOLT_JUMPS + seed * 3.0), 61.0);
}


// From one chance to the next in a straight line (-0.5 to 0.5).
float volt_jag(float at, float seed) {
	float cell = floor(at);

	return mix(volt_chance(cell + seed), volt_chance(cell + 1.0 + seed), fract(at)) - 0.5;
}


// How far aside it is there.
float volt_line(float along, float shape) {
	return volt_jag(along * 5.0, shape) + volt_jag(along * 13.0, shape * 1.3 + 5.0) * 0.45
		+ volt_jag(along * 31.0, shape * 0.7 + 9.0) * 0.18;
}


float volt_away(vec2 at, vec2 from, vec2 to) {
	vec2 way = to - from;

	return length(at - from - way * clamp(dot(at - from, way) / max(dot(way, way), 1e-6), 0.0, 1.0));
}


// How far `at` is (x along the sheet, y aside) from the line that runs `aside` and strays so much from there, and (y) from the
// branches it throws, `reach` long, mostly to the side below it.
vec2 volt_to(vec2 at, float aside, float strays, float reach, float seed) {
	float shape = seed * 7.0 + volt_clock(seed) * 3.17;
	float here = aside + volt_line(at.x, shape) * strays;
	float slope = (volt_line(at.x + 0.02, shape) - volt_line(at.x - 0.02, shape)) * strays / 0.04;
	vec2 near = vec2(abs(at.y - here) / sqrt(1.0 + min(slope * slope, 9.0)), 9.0);
	float cell = floor(at.x / VOLT_CELL);

	for (float beside = -1.0; beside < 2.0; beside += 1.0) {
		float one = cell + beside;

		if (volt_chance(one * 1.13 + shape) > 0.35) {
			float root = (one + 0.2 + 0.6 * volt_chance(one + shape + 3.3)) * VOLT_CELL;
			float side = volt_chance(one + shape + 11.0) > 0.35 ? -1.0 : 1.0;
			float far = side * reach * (0.45 + 0.8 * volt_chance(one + shape + 21.0));
			vec2 from = vec2(root, aside + volt_line(root, shape) * strays);
			vec2 bend = from + vec2(0.16 * (volt_chance(one + shape + 31.0) + 0.3), far * 0.45);
			vec2 end = bend + vec2(0.12 * (volt_chance(one + shape + 41.0) - 0.2), far * 0.55);

			near.y = min(near.y, min(volt_away(at, from, bend), volt_away(at, bend, end) + 0.004));
		}
	}

	return near;
}


// The light of a line `wide` metres wide, that far from it: white, and its colour round it.
vec3 volt_light(float away, float wide, vec3 colour) {
	return vec3(0.9, 0.97, 1.0) * 3.4 * smoothstep(wide * 1.3, wide * 0.4, away)
		+ colour * (0.5 * exp(-away / 0.045) + 0.13 * exp(-away / 0.13));
}
