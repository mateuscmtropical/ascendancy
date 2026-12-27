shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// What a strong starter spell leaves on the ground (SpellDust.mark): a wave of light that runs out
// and, behind it, what stays a while. Stars: rays and points of light that go out one by one. Wind:
// long curls of dust still turning. Ice: a fan of cracks that glow and cool.

const int STARS = 0;
const int WIND = 1;
const int ICE = 2;

instance uniform vec4 tint : source_color = vec4(0.7, 0.6, 1.0, 1.0);
// 0 to 1, the whole life.
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform int kind = 0;
instance uniform float seed = 0.0;
uniform float energy = 1.8;


float hash(vec2 point) {
	point = fract(point * vec2(0.3183, 0.3678) + 0.1) * 17.0;

	return fract(point.x * point.y * (point.x + point.y));
}


float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);

	blend = blend * blend * (3.0 - 2.0 * blend);

	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), blend.x), blend.y);
}


// Points of light in a grid, each with its own time to go out.
float points(vec2 point) {
	vec2 cell = floor(point * 7.0);
	vec2 spot = vec2(hash(cell + seed), hash(cell.yx + seed + 3.0)) * 0.6 + 0.2;
	vec2 off = abs(fract(point * 7.0) - spot);
	float glint = smoothstep(0.22, 0.0, off.x + off.y * 4.0) + smoothstep(0.22, 0.0, off.y + off.x * 4.0);

	return glint * smoothstep(0.0, 0.12, hash(cell + 9.0) + 0.1 - progress) * step(0.35, hash(cell + 5.0));
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float away = length(point);
	float turn = atan(point.y, point.x);
	float ran = 1.0 - pow(1.0 - clamp(progress * 3.6, 0.0, 1.0), 2.6);
	float rough = noise(vec2(turn * 4.0, seed * 20.0)) * 0.08;
	float front = exp(-abs(away + rough - ran * 0.94) * 26.0) * (1.0 - smoothstep(0.12, 0.3, progress));
	float inside = smoothstep(ran, ran * 0.7, away + rough) * smoothstep(1.0, 0.6, away);
	float fade = 1.0 - smoothstep(0.25, 1.0, progress);
	float left = 0.0;
	float dark = 0.0;

	if (kind == STARS) {
		float rays = pow(abs(sin(turn * 4.0 + seed * 6.0)), 40.0) * smoothstep(0.9, 0.1, away);

		left = points(point) * 1.2 + rays * 0.55 * fade * fade + 0.10 * smoothstep(0.8, 0.0, away) * fade;
		dark = 0.22 * smoothstep(0.75, 0.1, away) * fade;
	} else if (kind == WIND) {
		float curl = turn + log(away + 0.05) * 2.4 - progress * 5.0;
		// Whole turns only, or the noise would show a seam behind the hero.
		vec2 round_way = vec2(cos(curl), sin(curl));
		float broad = noise(round_way * 2.6 + seed * 9.0 + away * 1.5);
		float fine = noise(round_way * 7.0 + vec2(away * 5.0, seed * 5.0));
		float streaks = smoothstep(0.52, 0.85, broad) * smoothstep(0.35, 0.8, fine);

		left = streaks * 0.34 * fade * fade;
		dark = 0.0;
		front *= 0.4;
	} else {
		float bend = turn + noise(point * 4.0 + seed * 7.0) * 0.9;
		float cracks = exp(-abs(sin(bend * 4.5 + seed * 5.0)) * away * 34.0);
		float rings = exp(-abs(fract(away * 2.6 + noise(point * 5.0) * 0.6) - 0.5) * 24.0) * 0.4;

		left = (cracks + rings * cracks * 2.0) * smoothstep(0.95, 0.35, away) * fade;
		dark = 0.18 * smoothstep(0.8, 0.1, away) * fade;
	}

	float light = clamp(front + left * inside, 0.0, 1.3);

	ALBEDO = mix(pow(tint.rgb, vec3(2.0)), vec3(1.0), clamp(front * front + left * 0.35, 0.0, 0.9))
			* energy * light;
	ALPHA = clamp(light * 0.85 + dark * inside, 0.0, 1.0);
}
