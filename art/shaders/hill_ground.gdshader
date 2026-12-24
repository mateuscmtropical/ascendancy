shader_type spatial;

// Pele do morro que o corte parte (GrassyHill): a relva do chão gerado, com a mesma conta dele, para
// o pé do morro sumir no campo. A ladeira conta como chão plano: nela não aparece rocha.

#include "res://art/shaders/wilds_ground_color.gdshaderinc"

// Cor do bioma (WildsChunkBuilder.MEADOW_GRASS), como vem na cor de vértice do chão gerado.
uniform vec4 biome_color_code = vec4(0.36, 0.66, 0.2, 0.0);

varying vec3 world_position;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	float camera_distance = length(world_position - CAMERA_POSITION_WORLD);

	vec3 lean;

	ALBEDO = wilds_ground_albedo(
			world_position,
			vec3(0.0, 1.0, 0.0),
			vec3(0.0, 1.0, 0.0),
			biome_color_code,
			camera_distance,
			lean
	);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
