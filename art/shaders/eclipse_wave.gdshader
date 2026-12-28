shader_type spatial;
render_mode blend_premul_alpha, cull_disabled, unshaded, shadows_disabled, fog_disabled, depth_draw_never;

// What a held blow of Eclipse throws (EclipseWave), drawn with the same brush as its fire
// (black_fire): ink that tears into licks behind, its skin burning violet here and there. X spans
// the blade, Z follows the blow. stroke 1 is the jet of the thrust; 2 and 3 are the crescent of
// the side cut and of the great one, a blade of black fire that runs to the end of its way, comes
// to a point where it left the sword and is eaten from the tail on. Two fins share the shader.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float age = 0.0;
instance uniform float stroke = 1.0;
instance uniform float fin = 0.0;
varying float along;
varying float across;

void vertex() {
	float t = UV.y;
	float side = UV.x * 2.0 - 1.0;
	float lift = 0.1 * sin(13.0 * t - age * 9.0) * t;

	if (stroke < 1.5) {
		lift = sin(t * 14.0 - age * 13.0 + fin * 3.14) * 0.15 * smoothstep(0.0, 0.3, t);
	} else if (stroke < 2.5) {
		lift += side * 0.09 * t + fin * 0.12;
	}

	VERTEX = vec3(side * 0.5, lift, t);
	along = t;
	across = side;
}

void fragment() {
	float s = abs(across);
	vec2 run = vec2(across * 0.7 + stroke * 0.31 + fin * 0.43, along * 0.5 - age * 1.1);
	float grain = texture(noise, run).r * 0.65 + texture(noise, run * vec2(3.1, 1.7)).r * 0.35;
	float reach = min(age * (stroke > 2.5 ? 2.8 : 4.0), 1.0) * 1.04;
	float behind;
	float torn;
	float ink;

	if (stroke < 1.5) {
		// A long tongue: thin at the point of the sword, full at two thirds, drawn out ahead.
		float shape = smoothstep(-0.05, 0.6, along) * pow(max(reach - along, 0.0), 0.45) * 1.25;
		behind = reach - along;
		torn = mix(1.0, 0.45, along);
		ink = shape - s;
	} else {
		float tail = mix(0.95, 0.4, s * s);
		behind = reach - 0.2 * s * s - along;
		torn = clamp(behind / tail, 0.0, 1.0);
		ink = min(behind * 8.0, (1.0 - behind / tail) * 1.3);
		ink = min(ink, (1.0 - s) * 2.6);
		ink = min(ink, (along / 0.34 - s) * 1.5);
	}

	ink -= (grain - 0.32) * mix(0.3, 1.7, torn);
	ink -= smoothstep(0.32, 1.0, age) * (0.55 + 1.1 * torn) + fin * 0.18;

	float body = smoothstep(0.0, 0.1, ink);
	float alight = smoothstep(0.38, 0.7, texture(noise, run * 0.8 + vec2(0.31, 0.0)).r);
	// The great cut is a black one: of its edge only a hair burns.
	float halo = stroke < 1.5 ? 0.22 : (stroke < 2.5 ? 0.09 : 0.03);
	float deep = stroke > 2.5 ? 0.09 : 0.2;
	float skin = smoothstep(-halo, 0.02, ink) * smoothstep(deep, 0.0, ink) * (0.12 + 0.88 * alight);
	float edge = smoothstep(0.05, 0.0, abs(behind)) * body * (1.0 - smoothstep(0.2, 0.7, age));

	ALBEDO = vec3(0.003, 0.001, 0.008) * body + vec3(0.34, 0.05, 1.0) * skin * 0.65;
	ALBEDO += vec3(1.3, 0.5, 2.1) * (pow(clamp(skin, 0.0, 1.0), 3.0) * 0.8 + edge * alight);
	ALPHA = clamp(max(body, skin * 0.35), 0.0, 1.0);
}
