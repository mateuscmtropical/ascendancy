// The fire of Eclipse, for whatever it burns on: the sword, who holds it, what it cuts and who it
// burns. It is a real fire: 48 frames of the density of one, simulated over a strip of floor
// (tools_src/bake_black_fire.py), that go round and round and repeat along the strip. Row 0 is the
// floor. Black where it is thick and thinning out to nothing, with a breath of ash light in what is
// thin: that, and not a line, tells it from the dark.

const vec3 ASH = vec3(0.74, 0.74, 0.84);
const float FRAMES = 48.0;
const float ROWS = 160.0;


// How thick the fire is: u goes along the floor in widths of the strip, v up from the floor (0..1).
float fire_at(sampler2DArray fire, float u, float v, float clock) {
	float frame = fract(clock * 36.0 / FRAMES) * FRAMES;
	float row = clamp(v, 0.5 / ROWS, 1.0 - 0.5 / ROWS);
	float now = textureLod(fire, vec3(u, row, floor(frame)), 0.0).r;
	float next = textureLod(fire, vec3(u, row, mod(floor(frame) + 1.0, FRAMES)), 0.0).r;

	return mix(now, next, fract(frame)) * step(0.0, v) * smoothstep(1.0, 0.9, v);
}


// The ink of that thickness, premultiplied. lit is more light in it, as at its root (0..1).
vec4 inked(float thick, float lit) {
	float black = smoothstep(0.04, 0.27, thick);
	float thin = smoothstep(0.03, 0.12, thick) * (1.0 - smoothstep(0.12, 0.42, thick));
	float depth = 1.0 - smoothstep(0.22, 0.75, thick);

	return vec4(ASH * (thin * 0.014 + black * (0.0008 + depth * 0.006 + lit * 0.01)), black * 0.97);
}


// The fire off a straight piece (the sword, an arm), on the sheet that shows it. p is the point (m),
// x across the piece and y along it; it burns from ends.x to ends.y, off a surface at half_wide from
// its middle. wind is which way the fire goes, tall how high it burns (m) and
// fill how full it is round what stands. A piece that lies burns
// off its back, all along it, and to windward its edge is clean; one that stands burns round it
// from its foot to over its head, tongue over tongue. Gives how thick it is and how near its root.
vec2 flames_off(
	sampler2DArray fire, vec2 p, vec2 ends, float half_wide, vec2 wind, float tall, float fill, float seed, float clock
) {
	vec2 best = vec2(0.0);
	float lies = smoothstep(0.3, 0.6, abs(wind.x));
	float side = wind.x < 0.0 ? -1.0 : 1.0;

	if (lies > 0.0) {
		vec2 way = normalize(vec2(max(abs(wind.x), 0.4), wind.y));
		float off = p.x * side - half_wide * 0.8;
		float up = off / way.x;
		float root = p.y - up * way.y;
		float v = up / max(tall, 0.001);
		// It dies out towards both ends, by coming apart and not by a cut.
		float reach = min(0.2, (ends.y - ends.x) * 0.4);
		float full = smoothstep(ends.x - 0.01, ends.x + reach * 0.5, root)
			* (1.0 - smoothstep(ends.y - reach, ends.y, root));
		float thick = fire_at(fire, root / (tall * 1.35) * way.x + seed, v, clock);

		thick = (thick + smoothstep(0.3, 0.0, v) * 0.2) * smoothstep(0.0, 0.4, full);
		thick -= (1.0 - full) * 0.4 * smoothstep(0.0, 0.35, v) + (1.0 - lies) * 0.8;
		thick *= smoothstep(0.0, 0.004, off);
		best = vec2(thick, exp(-max(off, 0.0) / 0.01) * full * lies);
	}

	if (lies < 1.0) {
		// One fire over another, from the foot to the head.
		float foot = wind.y < 0.0 ? -ends.y : ends.x;
		float along = p.y * (wind.y < 0.0 ? -1.0 : 1.0) - foot;
		float stair = tall * 0.7;
		float top = floor((ends.y - ends.x) / stair);

		for (float under = 0.0; under < 2.0; under += 1.0) {
			float floor_of = floor(along / stair) - under;
			float v = (along - floor_of * stair) / tall;
			// Leaning, the fire goes straight up all the same.
			float across = p.x - wind.x / max(abs(wind.y), 0.3) * v * tall;
			float wide = half_wide * 0.95 + tall * 0.24 * smoothstep(0.0, 0.3, v) * (1.0 - 0.6 * v);
			float thick = fire_at(fire, across / (tall * 1.35) + seed + floor_of * 0.37, v, clock + floor_of * 0.23);

			thick += fill * (1.0 - v) - pow(abs(across) / wide, 3.0) * 0.45 - lies * 0.8;
			// With no filling (the sword) a breath of air is left on each side: its shape shows.
			thick -= (1.0 - smoothstep(0.0, 0.03, abs(p.x) - half_wide)) * 0.4 * step(fill, 0.0);
			thick -= smoothstep(0.16, 0.0, v) * 0.5 + step(floor_of, -0.5) + step(top + 0.5, floor_of);
			best.x = max(best.x, thick);
		}
	}

	return best;
}


// Lays a second layer of premultiplied colour over the first.
vec4 laid_over(vec4 under, vec4 over) {
	return over + under * (1.0 - over.a);
}


// Lets go of a sheet before its border, so that no straight line shows. at is its UV.
float off_border(vec2 at) {
	vec2 inside = smoothstep(vec2(0.0), vec2(0.16), at) * smoothstep(vec2(0.0), vec2(0.16), 1.0 - at);

	return inside.x * inside.y;
}
