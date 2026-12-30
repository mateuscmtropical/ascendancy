shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// A onda que um corpo pesado levanta na água do charco (WaveRing): crista clara, pé escuro e cheia de
// falhas; UV.y = 0 no chão e 1 na crista, UV.x em volta.

uniform vec3 deep_color : source_color = vec3(0.05, 0.12, 0.03);
uniform vec3 crest_color : source_color = vec3(0.62, 0.85, 0.35);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
// Preto, é água; com cor, é a poeira de um baque no chão seco.
instance uniform vec4 dust : source_color = vec4(0.0, 0.0, 0.0, 1.0);


void fragment() {
	float ripple = 0.5 + 0.5 * sin(UV.x * 150.0 + sin(UV.x * 47.0 + TIME * 4.0) * 2.0);
	float crest = smoothstep(0.45, 0.95, UV.y + ripple * 0.18);

	ALBEDO = mix(deep_color, crest_color, crest);
	EMISSION = crest_color * crest * 0.35;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;

	if (dust.r > 0.0) {
		ALBEDO = dust.rgb * (0.7 + 0.5 * crest);
		EMISSION = dust.rgb * 0.12 * crest;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	}

	ALPHA = clamp((0.55 + 0.4 * crest) * (1.0 - smoothstep(0.9, 1.0, UV.y) * ripple), 0.0, 1.0) * fade;
}
