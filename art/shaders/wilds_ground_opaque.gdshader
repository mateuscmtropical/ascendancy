shader_type spatial;

// Chão opaco do mundo gerado (sem discard: permite Early-Z de hardware no pré-passe, na cor e na
// sombra). Pedaços que recebem uma cratera (WildsScars) trocam o material para wilds_ground.tres.

#include "res://art/shaders/wilds_ground_color.gdshaderinc"

varying vec3 world_position;
varying vec3 world_normal;
varying float road_mask;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	road_mask = UV.x;
}


void fragment() {
	float camera_distance = length(world_position - CAMERA_POSITION_WORLD);

	ALBEDO = wilds_ground_albedo(world_position, world_normal, COLOR, road_mask, camera_distance);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
