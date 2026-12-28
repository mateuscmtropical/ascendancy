shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The frost a tooth of ice leaves on the ground (FrostSpike): white feathers that run out from its
// foot, thinner to the rim, and shrink back to the middle as they melt.

instance uniform float grown : hint_range(0.0, 1.0) = 1.0;
instance uniform float melted : hint_range(0.0, 1.0) = 0.0;
instance uniform float seed = 0.0;
uniform vec3 frost_color : source_color = vec3(0.8, 0.93, 1.0);
uniform float strength = 0.62;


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


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float away = length(point);
	float turn = atan(point.y, point.x) + seed * 6.28;
	float feathers = noise(vec2(turn * 5.0 + seed * 31.0, away * 3.0)) * 0.6
			+ noise(point * 9.0 + seed * 17.0) * 0.4;
	float reach = grown * (1.0 - melted * 0.9) * (0.45 + 0.6 * feathers);
	float body = smoothstep(reach, reach * 0.45, away);

	// Cold light in the cracks while it is fresh, and crystals that catch the sun.
	float cracks = exp(-abs(sin((turn + noise(point * 5.0) * 0.9) * 5.0 + seed * 9.0)) * away * 30.0)
			* (1.0 - smoothstep(0.0, 0.3, melted));
	vec2 cell = floor(point * 26.0);
	float glint = step(0.93, hash(cell + seed * 13.0))
			* smoothstep(0.55, 1.0, sin(TIME * 2.0 + hash(cell.yx) * 30.0));

	ALBEDO = frost_color * mix(0.8, 1.15, feathers) + vec3(0.05, 0.45, 1.1) * cracks + vec3(1.2) * glint;
	ALPHA = clamp(body * strength * (1.0 - melted * melted) * (mix(0.55, 1.0, feathers) + cracks * 0.6 + glint), 0.0, 1.0);
}
