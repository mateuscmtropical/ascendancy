shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// O aviso no chão de um golpe que corre numa linha (ChainLash): as beiras acesas e a rachadura que
// anda da ponta presa até o fim. progress vai de 0 a 1 no tempo do aviso; length, em metros.

uniform vec3 ring_color : source_color = vec3(1.0, 0.36, 0.1);
uniform vec3 shade_color : source_color = vec3(0.02, 0.01, 0.01);
uniform float glow = 2.2;
uniform float length = 10.0;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;


void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float along = UV.y * length;
	float dashes = 0.6 + 0.4 * smoothstep(-0.2, 0.2, sin(along * 3.4 - TIME * 14.0));
	float rim = smoothstep(0.84, 0.9, across) * (1.0 - smoothstep(0.97, 1.0, across)) * dashes;
	float jag = 0.12 * sin(along * 5.1) + 0.07 * sin(along * 13.7);
	float crack = 1.0 - smoothstep(0.03, 0.14, abs((UV.x - 0.5) * 2.0 - jag));
	float grown = 1.0 - smoothstep(progress * 1.3 - 0.08, progress * 1.3, UV.y);
	float hot = max(rim, crack * grown);
	float shade = 0.4 * (1.0 - across * 0.5) * (0.35 + 0.65 * progress);
	float ends = smoothstep(0.0, 0.04, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));

	ALBEDO = mix(shade_color, ring_color * glow, clamp(hot, 0.0, 1.0));
	ALPHA = clamp(max(shade, hot * (0.45 + 0.55 * progress)), 0.0, 1.0) * ends * smoothstep(0.0, 0.12, progress + 0.02);
}
