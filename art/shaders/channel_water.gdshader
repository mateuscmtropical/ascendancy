shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// A água que corre no canal dos Arcos Longos e cai onde ele quebrou (WaterRibbon).
// UV.x = de uma beira à outra; UV.y = metros desde a comporta; UV2.x = 0 deitada, 1 em queda;
// UV2.y = quanto da queda já passou. front: até que metro a água já chegou.

uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.34, 0.62, 0.62);
uniform vec3 deep_color : source_color = vec3(0.07, 0.27, 0.34);
uniform vec3 foam_color : source_color = vec3(0.93, 0.98, 1.0);
uniform float front = 1.0e6;
// Quanto de água há (as sarjetas, que enchem e secam com a chuva).
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float calm_speed = 1.7;
uniform float fall_speed = 7.5;

void fragment() {
	float steep = UV2.x;
	float ragged = texture(foam_noise, vec2(UV.x * 0.4, UV.y * 0.11)).r;
	float behind = front - UV.y + (ragged - 0.5) * 2.4;

	if (behind < 0.0) {
		discard;
	}

	float run = UV.y - TIME * mix(calm_speed, fall_speed, steep);
	vec2 flat_at = vec2(UV.x * 0.8, run * 0.3);
	vec3 ripple = mix(texture(ripple_normal_a, flat_at).rgb, texture(ripple_normal_b, flat_at * 1.7 + 0.37).rgb, 0.5);
	float streak = texture(foam_noise, vec2(UV.x * 1.3, run * mix(0.12, 0.05, steep))).r;
	float fine = texture(foam_noise, vec2(UV.x * 3.1 + 0.21, run * mix(0.3, 0.11, steep))).r;
	float lace = streak * 0.6 + fine * 0.4;
	float side = abs(UV.x - 0.5) * 2.0;
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);
	float newest = 1.0 - smoothstep(0.0, 3.0, behind);
	float calm_foam = smoothstep(0.62, 0.8, lace + side * side * 0.22) * 0.75;
	float fall_foam = smoothstep(0.3, 0.72, lace + 0.14 + UV2.y * 0.12);
	float foam = clamp(max(mix(calm_foam, fall_foam, steep), newest), 0.0, 1.0);
	// A cortina abre em fios nas beiras e no pé.
	float torn = smoothstep(0.0, 0.3, lace + 0.42 - side * side * 0.55 - UV2.y * 0.3);

	ALBEDO = mix(mix(deep_color, shallow_color, clamp(fresnel + ripple.x * 0.5, 0.0, 1.0)), foam_color, foam);
	ALPHA = mix(mix(0.78, 0.95, foam), mix(0.45, 0.92, foam) * torn, steep) * amount;
	NORMAL_MAP = ripple;
	NORMAL_MAP_DEPTH = mix(0.55, 0.9, steep);
	ROUGHNESS = mix(0.07, 0.6, foam);
	SPECULAR = 0.7;
}
