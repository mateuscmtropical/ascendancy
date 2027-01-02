shader_type spatial;
render_mode cull_disabled;

// A body the fire has killed (CreatureCinder). Its own skin turns to coal in patches while it falls
// (`charred`), with embers alive in the cracks; at the end the fire eats it away hole by hole, each
// hole ringed by a burning edge (`gone`), until nothing is left. Always opaque: the coal body that
// only faded was a pane of glass, and one glow over all of it was an orange paper cut-out in the
// halls, where the eye is opened wider (KeepGloom.BRIGHTNESS). The pattern is measured in metres on
// the body, not on its UVs, so a goblin, a boar and a suit of armour crack alike.

// The skin it had: the same colour, paint and cut-out as in the creature's own material.
uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float painted : hint_range(0.0, 1.0) = 0.0;
uniform float cutout : hint_range(0.0, 1.0) = 0.0;
uniform float skin_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float skin_roughness : hint_range(0.0, 1.0) = 0.9;
// Coal, the pale ash on its lumps, and the two heats of the ember: in the cracks and at the edge.
uniform vec3 coal : source_color = vec3(0.045, 0.034, 0.032);
uniform vec3 ash : source_color = vec3(0.3, 0.26, 0.25);
uniform vec3 ember : source_color = vec3(1.0, 0.24, 0.03);
uniform vec3 white_heat : source_color = vec3(1.0, 0.72, 0.3);
uniform float crack_energy = 2.6;
uniform float edge_energy = 4.0;
// Lumps and cracks per metre, and how thin a crack is (nearer 1, thinner).
uniform float lumps = 7.0;
uniform float cracks = 5.5;
uniform vec2 crack_width = vec2(0.9, 0.985);
// How deep the crust looks (metres).
uniform float crust = 0.012;
// How much of the body (in lump heights) the burning edge and the heat around it take.
uniform float edge_width = 0.07;
uniform float heat_width = 0.26;

// 0 = its own skin, 1 = coal all over.
uniform float charred : hint_range(0.0, 1.0) = 0.0;
// 0 = whole, 1 = eaten away.
uniform float gone : hint_range(0.0, 1.0) = 0.0;

varying vec3 spot;


float hash(vec3 point) {
	point = fract(point * 0.3183099 + 0.1) * 17.0;

	return fract(point.x * point.y * point.z * (point.x + point.y + point.z));
}


// Smooth value noise in 3D (0 to 1): the eight corners of the cell, blended.
float value_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 blend = fract(point);

	blend = blend * blend * (3.0 - 2.0 * blend);

	return mix(
			mix(mix(hash(cell), hash(cell + vec3(1, 0, 0)), blend.x),
					mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), blend.x), blend.y),
			mix(mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), blend.x),
					mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), blend.x), blend.y),
			blend.z);
}


float rough_noise(vec3 point) {
	return value_noise(point) * 0.58 + value_noise(point * 2.07 + 3.1) * 0.28
			+ value_noise(point * 4.13 + 7.7) * 0.14;
}


void vertex() {
	// From the body, not from the world: it rises a little while it goes, and the pattern with it.
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD;
}


void fragment() {
	vec4 own = texture(skin, UV) * tint;
	// Value noise bunches around 0.5: stretch it back to the full range.
	float lump = clamp(0.5 + (rough_noise(spot * lumps) - 0.5) * 1.9, 0.0, 1.0);
	// The cracks run where a second noise crosses its middle: thin lines that branch and close.
	float vein = 1.0 - abs(rough_noise(spot * cracks + 11.3) * 2.0 - 1.0);
	// The thinnest lumps go first, the last crumb at the very end.
	float left = lump * 0.84 + 0.14 - gone * 1.02;

	if (own.a < cutout || left < 0.0) {
		discard;
	}

	// It chars in patches that spread, not all at once.
	float coaled = smoothstep(lump * 0.55, lump * 0.55 + 0.45, charred);
	float crack = smoothstep(crack_width.x, crack_width.y, vein) * coaled;
	float is_going = smoothstep(0.0, 0.08, gone);
	float edge = (1.0 - smoothstep(0.0, edge_width, left)) * is_going;
	float heated = (1.0 - smoothstep(0.0, heat_width, left)) * is_going;
	// Embers breathe, each in its own time.
	float breath = 0.68 + 0.32 * sin(TIME * 3.1 + lump * 15.0 + vein * 4.0);

	// The crust: lumps stand out and cracks sink, from how the height changes across the pixel.
	float height = (lump * 0.6 - smoothstep(crack_width.x - 0.12, 1.0, vein)) * crust * coaled;
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 side_a = cross(down, NORMAL);
	vec3 side_b = cross(NORMAL, across);
	float area = dot(across, side_a);

	NORMAL = normalize(abs(area) * NORMAL
			- sign(area) * (dFdx(height) * side_a + dFdy(height) * side_b) + NORMAL * 1e-9);

	ALBEDO = mix(own.rgb * mix(vec3(1.0), COLOR.rgb, painted),
			mix(coal, ash, smoothstep(0.58, 0.95, lump) * 0.55), coaled);
	METALLIC = skin_metallic * (1.0 - coaled);
	ROUGHNESS = mix(skin_roughness, 0.96, coaled);
	SPECULAR = mix(0.5, 0.2, coaled);
	EMISSION = ember * (crack * breath + heated * heated * 0.7) * crack_energy
			+ mix(ember, white_heat, edge) * edge * edge_energy;

	// Through the holes, the inside of the far wall: lit by what still burns.
	if (!FRONT_FACING) {
		EMISSION += ember * is_going * lump * (1.0 - gone) * 0.6;
	}
}
