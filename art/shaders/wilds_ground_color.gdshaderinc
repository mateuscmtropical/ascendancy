// Cor do chão do mundo gerado: relva na cor do bioma com manchas largas e miúdas de ruído,
// clareiras de terra, areia na margem e rocha nas ladeiras íngremes. Usada pelo chão dos pedaços
// (wilds_ground.gdshader) e pelo chão de cratera que toma o lugar dele (wilds_scar.gdshader), para
// os dois casarem na emenda.

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 rock_color : source_color = vec3(0.66, 0.59, 0.46);
uniform vec3 bare_soil_color : source_color = vec3(0.44, 0.37, 0.24);
// y da normal: acima de rock_slope_start é relva, abaixo de rock_slope_full é rocha.
uniform float rock_slope_start = 0.8;
uniform float rock_slope_full = 0.62;
uniform float bare_patch_share : hint_range(0.0, 1.0) = 0.55;

vec3 grass_color(vec3 biome_color, float broad, float fine) {
	return biome_color * mix(0.8, 1.18, broad) * mix(0.9, 1.1, fine);
}

// ground_color: a cor do vértice do pedaço (relva do bioma; alfa = quanto é areia de margem).
vec3 wilds_ground_albedo(vec3 point, vec3 up, vec4 ground_color) {
	float broad = texture(detail_noise, point.xz * 0.009).r;
	float fine = texture(detail_noise, point.xz * 0.17).r;
	float patches = texture(detail_noise, point.xz * 0.041 + vec2(0.37, 0.61)).r;
	float bare_patch = smoothstep(0.68, 0.8, patches * (0.8 + 0.4 * fine)) * bare_patch_share;
	float steepness = 1.0 - smoothstep(rock_slope_full, rock_slope_start, up.y + (fine - 0.5) * 0.1);
	vec3 biome_color = pow(ground_color.rgb, vec3(2.2));
	vec3 ground = mix(grass_color(biome_color, broad, fine), bare_soil_color * (0.85 + 0.3 * fine), bare_patch);

	ground = mix(ground, biome_color * (0.9 + 0.2 * fine), ground_color.a);
	return mix(ground, rock_color * (0.72 + 0.5 * broad * fine + 0.2 * fine), steepness);
}
