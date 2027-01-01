shader_type spatial;
// The fire the great sword of the forsworn knight leaves on the floor (KnightPyre, KnightFurrow): tongues that are thrown out of
// where it broke, or that stay and burn there, each on a sheet that turns round its own way to face the eye. All four corners of
// a tongue are at its root: NORMAL is its way, UV.x goes across it and UV.y from the root (0) to the tip (1). UV2: its seed, and
// half as wide as it is. COLOR.r: when it is gone, as a share of the whole time; COLOR.g: how long it is; COLOR.b: 1 if it is
// thrown, 0 if it stays; COLOR.a: how fresh it is, for a sheet with tongues of more than one age. Lengths in sizes of the thing.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;

#include "res://features/floor/knight_fire.gdshaderinc"

// The share of its time in which a tongue comes out.
const float GROWS = 0.09;

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 brink : source_color = vec4(0.58, 0.11, 0.0, 1.0);

varying float seed;
varying vec2 reach;
varying float gone;
varying float thrown;


void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	float age = max(progress, 1.0 - COLOR.a);
	float grown = 1.0 - pow(1.0 - min(age / GROWS, 1.0), 3.0);
	vec3 way = normalize(NORMAL);
	vec3 side = cross(way, CAMERA_POSITION_WORLD - VERTEX);

	seed = UV2.x;
	thrown = COLOR.b;
	gone = clamp((age - GROWS) / max(COLOR.r - GROWS, 0.01), 0.0, 1.0);
	reach = vec2(UV2.y, COLOR.g) * size;
	// What stays burns lower and lower; what was thrown comes apart as it goes.
	VERTEX += way * UV.y * reach.y * max(grown, 0.05) * mix(1.0 - 0.6 * gone, 1.0, thrown)
		+ side / max(length(side), 0.0001) * (UV.x * 2.0 - 1.0) * reach.x;
}


void fragment() {
	float up = UV.y;
	float across = UV.x * 2.0 - 1.0;
	float clock = TIME + seed;
	// It bends with the air, more and more towards its tip.
	float air = texture(noise, vec2(up * reach.y * 0.35 + seed, across * reach.x * 0.5 + seed * 3.1 - clock * 0.6)).r - 0.5;
	float bent = across + air * 1.3 * up;
	float eaten = texture(noise, vec2(bent * reach.x * 0.6 + seed * 1.7, up * reach.y * 0.45 + seed - clock * 0.3)).r;
	float stays = 1.0 - thrown;
	float wide = mix(0.66, 0.09, pow(up, 1.1)) * (1.0 - 0.35 * gone) * mix(0.3 + 0.44 * stays, 1.0, smoothstep(0.0, 0.2, up));
	float side = abs(bent) / wide;
	float young = 1.0 - smoothstep(0.0, 0.45, gone);
	float torn = gone * gone * (0.3 + 0.8 * eaten);
	// What stays stands on a round foot, not on a straight line, and is less hot there.
	float foot = up + (eaten - 0.5) * 0.06 - stays * 0.085 * pow(min(abs(bent) / 0.5, 1.4), 2.0);
	// A thrown one lets go of the floor first.
	float left = mix(1.0, smoothstep(gone * 1.15 - 0.5, gone * 1.15 + 0.02, up + (eaten - 0.5) * 0.7), thrown);
	float shown = left * smoothstep(1.0, 0.86, abs(across)) * smoothstep(0.0, 0.06, foot) * step(gone, 0.999);
	float full = smoothstep(0.95, 0.0, up) * young * 0.95 + smoothstep(0.5, 0.0, up) * 0.4 * (1.0 - gone)
		- stays * smoothstep(0.16, 0.0, foot) * 0.3;
	float at = seed + bent * reach.x / max(reach.y, 0.01);
	float great = fire_at(fire, at, up * 0.9, clock) + full - pow(side, 2.4) * 0.75 - torn;
	float small = fire_at(fire, at * 1.9 + 0.37, up * 0.95, clock * 1.2 + 0.4) * 0.9 + full * 0.55 - pow(side, 2.2) * 0.8 - torn;
	vec4 burn = laid_over(burning(great * shown, brink.rgb), burning(small * shown, brink.rgb)) * off_the_eye(VERTEX);

	ALBEDO = burn.rgb;
	ALPHA = clamp(burn.a, 0.0, 1.0);
}
