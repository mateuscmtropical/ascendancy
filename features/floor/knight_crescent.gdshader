shader_type spatial;
// A cut of the forsworn knight that left his blade (KnightCrescent): a crescent of the fire of the great sword, cream along the
// edge it flies with and torn into tongues behind it; in the last phase lightning runs along the edge. UV.x goes from one horn
// to the other, UV.y from the back (0) to the edge (1).
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://features/floor/knight_fire.gdshaderinc"
#include "res://features/floor/knight_volt.gdshaderinc"

uniform sampler2DArray fire : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// From horn to horn along the edge, and from the edge to the back in the middle (m).
uniform float arc = 4.6;
uniform float deep = 1.55;
instance uniform vec4 power : source_color = vec4(0.8, 0.5, 1.0, 1.0);
instance uniform vec4 brink : source_color = vec4(0.58, 0.11, 0.0, 1.0);
instance uniform float volt = 0.0;
instance uniform float fade = 1.0;


void fragment() {
	float horn = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = (UV.x - 0.5) * arc;
	float back = 1.0 - UV.y;
	float gone = 1.0 - fade;
	float air = texture(noise, vec2(along * 0.3 + 0.2, back * deep * 0.4 + TIME * 0.8)).r - 0.5;
	float eaten = texture(noise, vec2(along * 0.5, back * 0.7 - TIME * 0.4)).r;
	float far = back + air * 0.55 * smoothstep(0.08, 0.8, back);
	float torn = gone * (0.5 + 0.9 * eaten) + (1.0 - smoothstep(0.0, 0.22, horn)) * 0.45 * back;
	float body = smoothstep(0.62, 0.0, far) * 0.95;
	float great = fire_at(fire, (along + air * 0.5) / 3.3 + 0.1, far * 0.94, TIME * 1.1) * 0.95 + body - torn;
	float small = fire_at(fire, (along - air * 0.3) / 1.9 + 0.55, far * 1.05, TIME * 1.35 + 0.4) * 0.85 + body * 0.6 - torn;
	// The edge itself.
	float rim = smoothstep(0.055, 0.02, back) * smoothstep(0.0, 0.006, back) * smoothstep(0.0, 0.08, horn) * fade;
	vec4 cut = laid_over(burning(great, brink.rgb), burning(small, brink.rgb));

	cut = laid_over(cut, vec4(vec3(2.8, 2.4, 1.4) * rim, rim));

	if (volt > 0.0) {
		vec2 first = volt_to(vec2(along, back * deep), 0.06, 0.16, 0.55, 2.3);
		vec2 second = volt_to(vec2(along, back * deep), 0.42, 0.3, 0.5, 5.7);
		float ends = smoothstep(0.0, 0.1, horn) * smoothstep(1.0, 0.85, back) * fade * volt;

		cut.rgb += (volt_light(first.x, 0.02, power.rgb) + volt_light(first.y, 0.01, power.rgb) * 0.8
			+ volt_light(second.x, 0.011, power.rgb) * 0.8) * ends;
	}

	cut *= off_the_eye(VERTEX);
	ALBEDO = cut.rgb;
	ALPHA = clamp(cut.a, 0.0, 1.0);
}
