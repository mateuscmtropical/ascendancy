shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/water_hit_rings.gdshaderinc"

// Água parada de charco, no escuro: funda e quase preta, com ilhas de limo que boiam devagar e a borda
// comida. Não reflete o céu (está debaixo da terra), só as luzes do lugar.

uniform vec3 deep_color : source_color = vec3(0.018, 0.035, 0.016);
uniform vec3 scum_color : source_color = vec3(0.13, 0.19, 0.045);
uniform float scum_amount : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 world_position;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	vec2 spot = world_position.xz;
	float drift = texture(detail_noise, spot * 0.09 + TIME * 0.004).r;
	float grain = texture(detail_noise, spot * 0.43 - TIME * 0.003).r;
	float scum = smoothstep(0.62 - scum_amount * 0.25, 0.7 - scum_amount * 0.2, drift * 0.7 + grain * 0.3);
	vec3 first = texture(ripple_normal_a, spot * 0.22 + TIME * vec2(0.012, 0.008)).rgb;
	vec3 second = texture(ripple_normal_b, spot * 0.35 - TIME * vec2(0.009, 0.013)).rgb;

	ALBEDO = mix(deep_color, scum_color * (0.7 + 0.6 * grain), scum);
	NORMAL_MAP = mix(mix(first, second, 0.5), vec3(0.5, 0.5, 1.0), scum * 0.7);
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = mix(0.16, 0.7, scum);
	SPECULAR = mix(0.28, 0.1, scum);
	// O céu não chega aqui: sobra só o que as luzes riscam.
	RADIANCE = vec4(0.03, 0.045, 0.025, 1.0);
}
