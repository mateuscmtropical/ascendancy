shader_type spatial;
// What the blades of the forsworn knight leave in the air (BladeTrail.look, KnightArms; owner, 2027-01-01: lightning on the
// daggers, fire on the great sword, and both in the last phase). The fire is the one of the film he gave, in the colour of the
// knight: a crescent nearly white that tears into tongues, more of them bursting out of its edge, until only its lines are left
// and they go out in pieces. The lightning is a broken thread that runs along the edge over the combed glass of the cut, with
// others inside it, and throws branches out. UV: how far behind the blade (m), and from the hand (0) out (1). UV2: how fresh
// (1 at the blade), how wide (m).
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://features/floor/knight_fire.gdshaderinc"
#include "res://features/floor/knight_volt.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// How much there is of each.
uniform float fire_share = 0.0;
uniform float volt_share = 0.0;
uniform float glass_share = 0.0;
// The part of the sheet past the edge of the cut, for what bursts out of it.
uniform float crown = 0.25;
// The colour of the fire (knight_fire.gdshaderinc).
uniform float fury : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fresh : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform vec4 aged : source_color = vec4(0.06, 0.38, 0.95, 1.0);
// How high (m) what is left of it has gone up when it goes out.
uniform float climbs = 0.35;


float hairs(float at) {
	return mix(volt_chance(floor(at)), volt_chance(floor(at) + 1.0), smoothstep(0.0, 1.0, fract(at)));
}


void vertex() {
	float gone = 1.0 - UV2.x;

	VERTEX.y += gone * gone * climbs * fire_share;
}


// depth: how far (m) it is inside the edge; less than nothing outside. life: how fresh.
vec4 fire_of(vec2 at, float depth, float within, float beyond, float life) {
	float gone = 1.0 - life;
	float far = at.x;
	float broad = max(within * mix(0.16, 1.0, pow(life, 0.7)), 0.02);
	float deep = depth / broad;
	float air = texture(noise, vec2(far * 0.3 + 0.3, depth * 0.4 - TIME * 0.5)).r - 0.5;
	float eaten = texture(noise, vec2(far * 0.5 + 0.1, depth * 0.8 + 0.2)).r;
	float young = smoothstep(0.55, 0.9, life);
	float torn = gone * gone * (0.55 + 0.9 * eaten);

	// Inside the edge: thick while it is fresh, and then tongue over tongue.
	deep += air * 0.8 * smoothstep(0.1, 0.8, deep);

	float swept = far + depth * 1.1 + air * 0.5;
	// Whole white it was a plate; with the lightning in it, it is darker still, or the lightning is lost.
	float full = (smoothstep(1.02, 0.6, deep) * young * 0.95 + smoothstep(0.9, 0.0, deep) * 0.5 * life) * mix(0.7, 0.3, volt_share);
	float much = mix(0.95, 0.78, volt_share);
	// Where the blade came to a stop the sheet does not end in a straight line.
	float inside = step(0.0, depth) * step(deep, 1.0) * smoothstep(0.0, 0.02 + 0.6 * gone, far + (eaten - 0.5) * 0.8 * gone);
	vec4 burn = burning((fire_at(fire, swept / 4.2, deep * 0.92, TIME * 0.55) * much + full - torn) * inside, fury);

	burn = laid_over(burn, burning((fire_at(fire, swept / 2.3 + 0.4, deep, TIME * 0.8 + 0.3) * (much - 0.15) + full * 0.6 - torn) * inside, fury));

	// Hot lines that run the way of the cut.
	float one = abs(texture(noise, vec2(far * 0.11 - TIME * 0.12, at.y * 1.9 + air * 0.06)).r - 0.5);
	float two = abs(texture(noise, vec2(far * 0.19 + 0.5, at.y * 3.1 + 0.37)).r - 0.52);
	float line = clamp(smoothstep(0.035, 0.008, one) + 0.7 * smoothstep(0.03, 0.006, two), 0.0, 1.0);

	burn.rgb = mix(
		burn.rgb, tone_of(EDGE, fury) * 0.9,
		line * inside * (1.0 - young) * smoothstep(0.05, 0.35, life) * smoothstep(0.1, 0.35, burn.a) * 0.9
	);

	// The edge, that breaks.
	float thick = mix(0.012, 0.06, life);
	float rim = smoothstep(thick, thick * 0.3, abs(depth - 0.03 - thick * 0.5)) * smoothstep(0.0, 0.3, life)
		* smoothstep(gone * 0.9 - 0.15, gone * 0.9 + 0.05, eaten);

	burn = laid_over(burn, vec4(tone_of(EDGE, fury) * rim, rim));

	// And the tongues that burst out of it.
	float out_of_it = max(-depth, 0.0);
	float up = out_of_it / (beyond * mix(0.4, 1.0, smoothstep(0.02, 0.4, gone)));
	float blown = far + out_of_it * 1.2;
	float lets_go = step(depth, 0.0) * smoothstep(0.02, 0.14, gone);
	float great = fire_at(fire, blown / 3.1 + 0.2, up, TIME * 0.7) + smoothstep(0.55, 0.0, up) * 0.45 * life - torn * 0.9;
	float small = fire_at(fire, blown / 1.7 + 0.7, up * 1.35, TIME * 0.9 + 0.5) + smoothstep(0.45, 0.0, up) * 0.35 * life - torn * 0.9;

	return laid_over(burn, laid_over(burning(great * lets_go, fury), burning(small * lets_go, fury)));
}


// faces: how much of its face the sheet turns to the eye.
vec3 volt_of(vec2 at, float depth, float within, float beyond, float life, float faces) {
	vec3 light = vec3(0.0);
	vec3 tone = mix(aged.rgb, fresh.rgb, 0.25 + 0.75 * life);
	// Seen from its side it piles its lines up, and two daggers that whirl lay turn over turn of it: white, that was a plate that
	// hid him. There only the edge keeps its line, and what is old of it is thin and of the colour round it.
	float open = smoothstep(0.2, 0.85, faces);
	vec3 cools = mix(tone / max(max(tone.r, tone.g), tone.b) * 0.28, vec3(1.0), max(open, smoothstep(0.35, 0.8, life)));
	vec3 lasts = vec3(0.0, 0.25, 0.45);
	vec3 wide = vec3(0.016, 0.01, 0.008);

	for (int line = 0; line < 3; line++) {
		float seed = 1.0 + 1.37 * float(line);
		float runs = within * 0.31 * float(line) + 0.05;
		vec2 away = volt_to(vec2(at.x, depth), runs, 0.16, line == 0 ? beyond * 1.1 : within * 0.4, seed);
		float left = smoothstep(lasts[line], lasts[line] + 0.25, life) * (0.65 + 0.35 * volt_chance(floor(TIME * 30.0) + seed));

		light += (volt_light(away.x, wide[line], tone) + volt_light(away.y, wide[line] * 0.55, tone) * 0.8) * left
			* (line == 0 ? 1.0 : open);
	}

	return light * cools;
}


void fragment() {
	float life = clamp(UV2.x, 0.0, 1.0);
	float beyond = UV2.y * crown;
	float within = UV2.y - beyond;
	float depth = (1.0 - UV.y) * UV2.y - beyond;
	// Nothing of it ends where the sheet ends.
	float kept = smoothstep(1.0, 0.9, UV.y) * smoothstep(0.0, 0.07, life);
	vec4 cut = vec4(0.0);

	if (glass_share > 0.0) {
		float across = clamp(UV.y / (1.0 - crown), 0.0, 1.0);
		float combed = hairs(across * 23.0) * 0.55 + hairs(across * 61.0 + 7.0) * 0.45;
		// Just behind the blade it is only forming: whole, it was a plate with a straight side.
		float sheet = step(0.0, depth) * smoothstep(0.0, 0.75, across) * (0.1 + 1.05 * combed * combed)
			* smoothstep(0.0, 0.7, life - (1.0 - combed) * 0.45) * smoothstep(0.0, 0.5, UV.x + combed * 0.2) * glass_share;

		cut = vec4(mix(aged.rgb, fresh.rgb, life * life) * sheet * 1.5, sheet * 0.5) * (1.0 - 0.6 * fire_share);
	}

	if (fire_share > 0.0) {
		cut = laid_over(cut, fire_of(UV, depth, within, beyond, life) * fire_share);
	}

	if (volt_share > 0.0) {
		vec3 upright = cross(dFdx(VERTEX), dFdy(VERTEX));
		float faces = abs(dot(upright, VERTEX)) / max(length(upright) * length(VERTEX), 1e-9);

		// Its light does not whiten the fire under it.
		cut.rgb += volt_of(UV, depth, within, beyond, life, faces) * volt_share * (1.0 - 0.45 * fire_share);
	}

	cut *= kept * off_the_eye(VERTEX);
	ALBEDO = cut.rgb;
	ALPHA = clamp(cut.a, 0.0, 1.0);
}
