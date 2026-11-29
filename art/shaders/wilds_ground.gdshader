shader_type spatial;

// Chão do mundo gerado: relva na cor do bioma (cor do vértice) com manchas largas e miúdas de
// ruído, clareiras de terra, areia na margem (alfa do vértice) e rocha nas ladeiras íngremes.
// O relevo distante usa o mesmo shader com um furo redondo onde ficam os pedaços de perto.

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 rock_color : source_color = vec3(0.66, 0.59, 0.46);
uniform vec3 soil_color : source_color = vec3(0.44, 0.37, 0.24);
// y da normal: acima de rock_slope_start é relva, abaixo de rock_slope_full é rocha.
uniform float rock_slope_start = 0.8;
uniform float rock_slope_full = 0.62;
uniform float bare_patch_share : hint_range(0.0, 1.0) = 0.55;
uniform vec3 hole_center = vec3(0.0);
uniform float hole_radius = 0.0;

varying vec3 world_position;
varying vec3 world_normal;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}


vec3 grass_color(vec3 biome_color, float broad, float fine) {
	return biome_color * mix(0.8, 1.18, broad) * mix(0.9, 1.1, fine);
}


void fragment() {
	float broad = texture(detail_noise, world_position.xz * 0.009).r;
	float fine = texture(detail_noise, world_position.xz * 0.17).r;
	float patches = texture(detail_noise, world_position.xz * 0.041 + vec2(0.37, 0.61)).r;
	float bare_patch = smoothstep(0.68, 0.8, patches * (0.8 + 0.4 * fine)) * bare_patch_share;
	float steepness = 1.0 - smoothstep(rock_slope_full, rock_slope_start, world_normal.y + (fine - 0.5) * 0.1);
	vec3 biome_color = pow(COLOR.rgb, vec3(2.2));
	vec3 ground = mix(grass_color(biome_color, broad, fine), soil_color * (0.85 + 0.3 * fine), bare_patch);

	if (hole_radius > 0.0 && distance(world_position.xz, hole_center.xz) < hole_radius) {
		discard;
	}

	ground = mix(ground, biome_color * (0.9 + 0.2 * fine), COLOR.a);
	ALBEDO = mix(ground, rock_color * (0.72 + 0.5 * broad * fine + 0.2 * fine), steepness);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
