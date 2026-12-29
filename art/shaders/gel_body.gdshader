shader_type spatial;
// The body of the devouring slime (BossSheen): wet jelly instead of flat green plastic. The middle is
// deep and dark, the thin edges are light and let the hall through; bubbles rise inside; two soft
// highlights that follow the eye keep it wet where no lamp reaches. The small slimes have the same look
// painted in their texture; this one is ten times their size and needed it alive.
render_mode blend_mix, depth_prepass_alpha, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/black_wound.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.015, 0.2, 0.05);
uniform vec3 thin : source_color = vec3(0.34, 0.95, 0.24);
uniform float body_height = 2.0;
// How much of the place it mirrors: a dark hall, all of it; the open sky turned it to milk.
uniform float mirror : hint_range(0.0, 1.0) = 1.0;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
	wound_place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = wound_part(VERTEX, MODEL_MATRIX, wound_place);
}

// Seams never show: the picture is projected from the side the surface faces.
float cloud(vec3 at, vec3 way) {
	vec3 share = pow(abs(way), vec3(3.0));

	share /= share.x + share.y + share.z;

	return texture(noise, at.zy).r * share.x + texture(noise, at.xz).r * share.y
		+ texture(noise, at.xy).r * share.z;
}

float shine(vec3 mirrored, vec3 lamp, float width) {
	return smoothstep(1.0 - width, 1.0 - width * 0.1, dot(mirrored, normalize(lamp)));
}

void fragment() {
	if (wound_kind != 0 && wound_away(wound_place) < 0.0) {
		discard;
	}

	vec3 way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 place = spot / body_height;
	// Slime runs down the body.
	float run = cloud(place * vec3(2.2, 0.9, 2.2) + vec3(0.0, TIME * 0.035, 0.0), way);
	float froth = cloud(place * 5.0 - vec3(0.0, TIME * 0.06, 0.0), way);
	float facing = clamp(dot(normalize(NORMAL + (run - 0.5) * 0.35), VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 1.7);
	float bubble = smoothstep(0.66, 0.74, froth) * facing;
	vec3 mirrored = reflect(-VIEW, normalize(NORMAL + vec3(run - 0.5, froth - 0.5, 0.0) * 0.12));
	float wet = shine(mirrored, vec3(-0.45, 0.75, 0.5), 0.13) * 0.8
		+ shine(mirrored, vec3(0.6, 0.55, 0.45), 0.07) * 0.5;
	vec3 flesh = texture(skin, UV).rgb;

	ALBEDO = mix(mix(deep, flesh, 0.55 + 0.45 * run), thin, edge * 0.6);
	ROUGHNESS = mix(0.55, 0.08, mirror) + 0.18 * froth;
	SPECULAR = 0.8 * mirror;
	// Light that went in and comes out at the thin parts.
	EMISSION = thin * (edge * 0.28 + bubble * 0.1) + flesh * 0.1 + vec3(0.9, 1.0, 0.85) * wet * 0.4;
#ifndef WOUND_SOLID
	ALPHA = clamp(mix(0.97, 0.76, edge) + wet * 0.2, 0.0, 1.0);
#endif

	vec2 wound = wound_edge(wound_place, FRONT_FACING, false, TIME);

	ALBEDO *= wound.x;
	EMISSION = EMISSION * wound.x + vec3(0.86, 0.83, 1.0) * 3.6 * wound.y;
}
