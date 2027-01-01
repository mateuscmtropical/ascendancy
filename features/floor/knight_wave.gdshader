shader_type spatial;
// The round wave of fire that runs out of the leap of the forsworn knight (WaveRing.burn): a wall of flames that stand on the
// floor and lean back from where it goes, cream at their foot. UV.y = 0 on the floor and 1 at the crest, UV.x goes round.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://features/floor/knight_fire.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 brink : source_color = vec4(0.58, 0.11, 0.0, 1.0);

// How much wall there is to a strip of fire (m).
const float STRIP = 2.1;

varying float around;


void vertex() {
	around = TAU * length(MODEL_MATRIX[0].xyz);
	// The flames are higher than the wave that hurts, and trail behind it.
	VERTEX.xz *= 1.0 - UV.y * 0.06;
	VERTEX.y *= 1.35;
}


// The same flames all the way out: as the ring opens there are twice as many strips, little by little.
float all_round(float share, float at, float up, float clock) {
	float many = log2(max(around / STRIP, 1.0));
	float few = exp2(floor(many));

	return mix(
		fire_at(fire, share * few + at, up, clock),
		fire_at(fire, share * few * 2.0 + at, up, clock),
		smoothstep(0.2, 0.8, fract(many))
	);
}


void fragment() {
	float up = UV.y;
	float foot = smoothstep(0.55, 0.0, up);
	float torn = (1.0 - fade) * (0.4 + 0.8 * texture(noise, vec2(UV.x * 9.0, up * 0.6 - TIME * 0.4)).r);
	float great = all_round(UV.x, 0.1, up * 0.95, TIME * 0.9) + foot * 0.6 - torn;
	float small = all_round(UV.x, 0.63, up * 1.3, TIME * 1.2 + 0.4) * 0.9 + foot * 0.45 - torn;
	vec4 burn = laid_over(burning(great, brink.rgb), burning(small, brink.rgb)) * off_the_eye(VERTEX);

	ALBEDO = burn.rgb;
	ALPHA = clamp(burn.a, 0.0, 1.0);
}
