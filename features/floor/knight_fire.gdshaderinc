// The fire of the great sword of the forsworn knight, for whatever burns with it: the blade, its cuts and the floor it falls
// on. The live fire of black_flames in the colours of a hot one, as the film the owner gave draws it: cream where it is
// thick, then yellow, orange and red, and a brink that tells one tongue from the next.

#include "res://art/shaders/black_flames.gdshaderinc"

const vec3 FIRE_RED = vec3(1.15, 0.098, 0.012);
const vec3 FIRE_ORANGE = vec3(1.5, 0.39, 0.03);
const vec3 FIRE_YELLOW = vec3(1.9, 0.95, 0.15);
const vec3 FIRE_CREAM = vec3(2.3, 1.79, 0.83);


// How much of it is left at that place of the view: with the eye pressed into a corner behind the hero, one tongue hid the whole
// fight (seen in the film of 2027-01-01).
float off_the_eye(vec3 spot) {
	return smoothstep(0.8, 2.6, length(spot));
}


// The colour of a fire that thick, premultiplied. brink: what it cools to.
vec4 burning(float thick, vec3 brink) {
	float seen = smoothstep(0.05, 0.11, thick);
	vec3 tone = mix(brink, FIRE_RED, smoothstep(0.09, 0.2, thick));

	tone = mix(tone, FIRE_ORANGE, smoothstep(0.18, 0.38, thick));
	tone = mix(tone, FIRE_YELLOW, smoothstep(0.36, 0.62, thick));
	tone = mix(tone, FIRE_CREAM, smoothstep(0.66, 1.05, thick));

	return vec4(tone * seen, seen * mix(0.75, 0.97, smoothstep(0.1, 0.4, thick)));
}
