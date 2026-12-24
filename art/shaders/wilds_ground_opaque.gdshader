shader_type spatial;

// Chão opaco do mundo gerado (sem discard: permite Early-Z de hardware no pré-passe, na cor e na
// sombra). Pedaços que recebem uma cratera (WildsScars) trocam o material para wilds_ground.tres.

#include "res://art/shaders/wilds_ground_color.gdshaderinc"

varying vec3 world_position;
varying vec3 world_normal;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}


void fragment() {
	float camera_distance = length(world_position - CAMERA_POSITION_WORLD);

	float mountain_share = mountain_detail_share(camera_distance);

	float grazed;
	vec3 up = chiselled_normal(
		world_position, world_normal, CAMERA_POSITION_WORLD - world_position, grazed
	);
	vec3 lean;

	ALBEDO = wilds_ground_albedo(world_position, up, COLOR, camera_distance, lean);

	// As ravinas das serras entortam a luz aqui também: sem emenda de luz na borda do horizonte.
	if (mountain_share > 0.0 || dot(lean, lean) > 0.0 || dot(up, world_normal) < 0.9999) {
		vec3 relief = mountain_relief_normal(world_position, up, mountain_share) + lean;

		NORMAL = (VIEW_MATRIX * vec4(turned_from_sun(normalize(relief), grazed), 0.0)).xyz;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
