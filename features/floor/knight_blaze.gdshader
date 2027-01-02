shader_type spatial;
// The power on a blade of the forsworn knight (KnightBlaze; owner, 2027-01-01: lightning on the daggers, fire on the great
// sword, and both in the last phase). The steel is his own and is not drawn here: fire leaves both its sides, swept back by the
// way it goes, and lightning runs along it and jumps off it. What is drawn is one sheet that turns round the blade to face the
// eye. In metres: y from the grip to the point, x across.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;

#include "res://features/floor/knight_fire.gdshaderinc"
#include "res://features/floor/knight_volt.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// Where the steel begins and ends from the grip, half as wide as it is, and how high the fire burns off it; and half as thick.
uniform vec4 steel = vec4(0.13, 1.4, 0.056, 0.62);
uniform float thin = 0.009;
// How far the sheet goes past it: below and above it, and to each side.
uniform vec3 room = vec3(0.3, 0.7, 1.0);
// How much of the blade is alight, from the guard up, and how strong it is (more in a cut).
instance uniform float burns : hint_range(0.0, 1.0) = 0.0;
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;
instance uniform float charge : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 power : source_color = vec4(0.25, 0.62, 1.0, 1.0);
// The colour of the fire (knight_fire.gdshaderinc).
instance uniform float fury : hint_range(0.0, 1.0) = 0.0;
// Which way the fire is blown, in the world: up, and back from where the blade goes.
instance uniform vec3 blown = vec3(0.0, 1.0, 0.0);

varying vec2 spot;
varying vec2 wind;
varying vec2 ends;
varying float size;
// Half as wide as the steel looks from here: it is flat.
varying float seen;


void vertex() {
	vec3 grip = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;

	size = length(axis);
	axis /= max(size, 0.0001);

	vec3 side = cross(axis, CAMERA_POSITION_WORLD - grip);

	side /= max(length(side), 0.0001);
	ends = steel.xy * size;
	seen = abs(dot(side, MODEL_MATRIX[0].xyz)) * steel.z + abs(dot(side, MODEL_MATRIX[2].xyz)) * thin;
	spot = vec2((UV.x * 2.0 - 1.0) * room.z, mix(ends.x - room.x, ends.y + room.y, 1.0 - UV.y));
	wind = vec2(dot(blown, side), dot(blown, axis) + 0.12);
	VERTEX = grip + axis * spot.y + side * spot.x;
}


// Half as wide as the steel looks at that height: twice that over the guard, and nothing at the point.
float half_at(float height) {
	float share = (height - ends.x) / (ends.y - ends.x);

	return seen * (1.0 + 1.1 * smoothstep(0.26, 0.0, share)) * (1.0 - smoothstep(0.72, 1.02, share));
}


// Fire off one side of the blade: it burns from the guard to `lit`, goes `go` (out of that side, and along the blade), `tall`
// metres high where the blade is thick and lower and lower towards its point, in tongues as wide as `strip` lets them be. It
// starts at the edge: half of the steel, turned away from the eye, is behind this sheet, and nothing burns over it.
float off_side(vec2 at, float side, vec2 go, float lit, float tall, float strip, float seed, float clock) {
	float off = at.x * side - half_at(at.y) * 0.9;
	float up = off / go.x;
	float root = at.y - up * go.y;
	float share = (root - ends.x) / (ends.y - ends.x);
	float ragged = texture(noise, vec2(root * 0.55 + seed, clock * 0.2)).r - 0.5;
	float high = tall * smoothstep(-0.04, 0.22, share) * mix(1.0, 0.3, smoothstep(0.5, 1.02, share)) * (1.0 + ragged * 0.9);
	float up_it = up / max(high, 0.02);
	float burns_there = smoothstep(ends.x - 0.03, ends.x + 0.06, root) * (1.0 - smoothstep(lit - 0.03, lit + 0.04, root));
	float thick = fire_at(fire, root * go.x / strip + seed, up_it * 0.95, clock) + smoothstep(0.5, 0.0, up_it) * 0.34;

	return thick * burns_there * smoothstep(0.0, 0.006, off) - (1.0 - burns_there) * 0.5;
}


vec4 fire_on_it() {
	vec2 way = wind / max(length(wind), 0.001);
	float lit = mix(ends.x, ends.y, burns);
	float tall = steel.w * mix(0.85, 1.25, heat) * mix(0.5, 1.0, burns);
	// The air is never even: the tongues bend.
	float out_of_it = smoothstep(seen * 0.6, seen * 2.5 + 0.05, abs(spot.x));
	vec2 air = vec2(
		texture(noise, vec2(spot.y * 0.7 + 0.3, spot.x * 0.9 - TIME * 0.5)).r,
		texture(noise, vec2(spot.y * 0.6 - 0.2, spot.x * 1.1 - TIME * 0.42 + 0.5)).r
	) - 0.5;
	vec2 bent = spot + air * 0.24 * out_of_it;
	// Across the wind it burns off its lee; along it, off both its sides.
	float lies = smoothstep(0.25, 0.6, abs(way.x));
	float lee = way.x < 0.0 ? -1.0 : 1.0;
	vec2 away = normalize(vec2(max(abs(way.x), 0.35), way.y));
	vec2 along = normalize(vec2(0.42, way.y < 0.0 ? -1.0 : 1.0));
	// Over the hand it burns low.
	float low = (1.0 - smoothstep(ends.x - 0.02, ends.x + 0.16, spot.y)) * 0.9;
	float great = -1.0;
	float small = -1.0;
	float licks = flames_round(
		fire, bent, vec2(ends.x, lit - 0.08), max(seen, 0.016) * 1.2, normalize(vec2(way.x * 0.16, 1.0)), tall * 0.62, 0.24, 0.43, TIME * 1.15 + 0.3
	);

	if (lies > 0.0) {
		great = off_side(bent, lee, away, lit, tall, tall * 3.6, 0.13, TIME * 0.9) - (1.0 - lies) * 0.8;
		small = off_side(bent, lee, away, lit, tall * 0.6, tall * 2.1, 0.57, TIME * 1.1 + 0.5) - (1.0 - lies) * 0.8;
	}

	if (lies < 1.0) {
		great = max(great, off_side(bent, 1.0, along, lit, tall * 0.8, tall * 2.4, 0.31, TIME * 0.95) - lies * 0.8);
		small = max(small, off_side(bent, -1.0, along, lit, tall * 0.8, tall * 2.4, 0.77, TIME * 1.02 + 0.7) - lies * 0.8);
	}

	// Its light, round the steel and little over it.
	float half_wide = half_at(spot.y);
	float near = length(max(vec2(abs(spot.x) - half_wide, max(ends.x - spot.y, spot.y - lit)), vec2(0.0)));
	float over_it = smoothstep(half_wide * 1.1 + 0.004, half_wide * 0.8, abs(spot.x))
		* smoothstep(ends.x - 0.06, ends.x, spot.y) * smoothstep(ends.y, ends.y - 0.06, spot.y);
	float glow = (exp(-near / 0.05) * 0.34 + exp(-near / 0.17) * 0.16) * (0.6 + 0.6 * heat) * (1.0 - 0.75 * over_it);
	vec4 burn = vec4(tone_of(FULL, fury) * glow, glow * 0.12);

	burn = laid_over(burn, burning(great - low, fury));
	burn = laid_over(burn, burning(licks - low, fury));

	return laid_over(burn, burning(small - low, fury));
}


vec3 volt_on_it() {
	vec3 light = vec3(0.0);
	float half_wide = steel.z * size * 1.4;
	float long = ends.y - ends.x;

	for (int arc = 0; arc < 4; arc++) {
		float seed = 2.0 + 1.9 * float(arc);
		float shape = volt_clock(seed) + seed * 11.0;
		// It jumps from one place of the blade to another, and some of the time it is not there.
		float from = ends.x + long * (volt_chance(shape + 1.7) * 0.75 - 0.05);
		float to = from + long * mix(0.3, 0.75, volt_chance(shape + 5.1));
		float there = step(mix(0.62, 0.15, heat), volt_chance(shape + 9.3));
		float aside = (volt_chance(shape + 13.9) - 0.5) * half_wide * 2.4;
		// Past its ends there is only the light of them.
		float past = max(max(from - spot.y, spot.y - to), 0.0);
		vec2 away = volt_to(spot.yx, aside, half_wide * 1.5 + 0.03, 0.2 + 0.16 * heat, seed);

		away = sqrt(away * away + past * past);
		light += (volt_light(away.x, 0.008, power.rgb * 0.55) + volt_light(away.y, 0.0045, power.rgb * 0.4) * 0.7) * there;
	}

	return light;
}


void fragment() {
	vec4 shed = vec4(0.0);

	if (burns > 0.0) {
		shed = fire_on_it() * smoothstep(0.0, 0.1, burns);
	}

	if (charge > 0.0) {
		// Over the fire it is a part of it, and not one more.
		shed.rgb += volt_on_it() * charge * (1.0 - 0.3 * burns);
	}

	shed *= off_border(UV) * off_the_eye(VERTEX);
	ALBEDO = shed.rgb;
	ALPHA = clamp(shed.a, 0.0, 1.0);
}
