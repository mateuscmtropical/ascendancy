// The fire of the great sword of the forsworn knight, for whatever burns with it: the blade, its cuts and the floor it falls
// on. The live fire of black_flames in the colour of his power (owner, 2027-01-01: "O fogo do Aldric tem que ser azul, e
// quando ele vai pra terceira barra de vida ficar roxo com ele"): nearly white where it is thick, then pale, full and deep, and
// a brink that tells one tongue from the next.

#include "res://art/shaders/black_flames.gdshaderinc"

// The tones of each, from the brink of a tongue to the thick of it, and last the lines and edges that are hotter than all.
const int BRINK = 0;
const int DEEP = 1;
const int FULL = 2;
const int PALE = 3;
const int HEART = 4;
const int EDGE = 5;
const vec3 BLUE[6] = {
	vec3(0.004, 0.02, 0.4), vec3(0.012, 0.06, 1.05), vec3(0.03, 0.22, 1.6),
	vec3(0.1, 0.6, 2.0), vec3(0.75, 1.55, 2.4), vec3(1.3, 2.2, 2.8)
};
const vec3 PURPLE[6] = {
	vec3(0.085, 0.005, 0.34), vec3(0.18, 0.012, 0.95), vec3(0.34, 0.045, 1.6),
	vec3(0.62, 0.18, 2.0), vec3(1.35, 0.85, 2.4), vec3(2.0, 1.65, 2.8)
};


// How much of it is left at that place of the view: with the eye pressed into a corner behind the hero, one tongue hid the whole
// fight (seen in the film of 2027-01-01).
float off_the_eye(vec3 spot) {
	return smoothstep(0.8, 2.6, length(spot));
}


// One of its tones. fury: 0 blue, as his armour; 1 purple, as all of him in the last phase.
vec3 tone_of(int heat, float fury) {
	return mix(BLUE[heat], PURPLE[heat], fury);
}


// The colour of a fire that thick, premultiplied.
vec4 burning(float thick, float fury) {
	float seen = smoothstep(0.05, 0.11, thick);
	vec3 tone = mix(tone_of(BRINK, fury), tone_of(DEEP, fury), smoothstep(0.09, 0.2, thick));

	tone = mix(tone, tone_of(FULL, fury), smoothstep(0.18, 0.38, thick));
	tone = mix(tone, tone_of(PALE, fury), smoothstep(0.36, 0.62, thick));
	tone = mix(tone, tone_of(HEART, fury), smoothstep(0.66, 1.05, thick));

	return vec4(tone * seen, seen * mix(0.75, 0.97, smoothstep(0.1, 0.4, thick)));
}
