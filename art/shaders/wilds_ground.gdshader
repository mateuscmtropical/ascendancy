shader_type spatial;

// Chão do mundo gerado (cor em wilds_ground_color.gdshaderinc, pela cor do vértice). O relevo distante usa o mesmo shader com um furo redondo onde ficam os pedaços de perto,
// e os pedaços abrem furos retangulares onde um chão de cratera (WildsScars) toma o lugar deles.

#include "res://art/shaders/wilds_ground_color.gdshaderinc"

uniform vec3 hole_center = vec3(0.0);
uniform float hole_radius = 0.0;
// Furos (x mínimo, z mínimo, x máximo, z máximo); só os cutout_count primeiros valem.
uniform vec4 cutout_rects[8];
uniform int cutout_count = 0;
// O horizonte cobre quilômetros: fora do retângulo total, não examine os furos um a um.
uniform vec4 cutout_bounds = vec4(0.0);
// Pegada das cenas fixas: lá dentro o chão dos pedaços nunca fura (o chão de cratera não aparece).
uniform vec4 town_rects[4];
uniform int town_rect_count = 0;

varying vec3 world_position;
varying vec3 world_normal;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}


bool is_cut_out(vec2 point) {
	if (cutout_count == 0 || any(lessThanEqual(point, cutout_bounds.xy)) ||
			any(greaterThanEqual(point, cutout_bounds.zw))) {
		return false;
	}
	for (int index = 0; index < cutout_count; index++) {
		vec4 rect = cutout_rects[index];

		if (all(greaterThan(point, rect.xy)) && all(lessThan(point, rect.zw))) {
			return true;
		}
	}
	return false;
}


// Pegada das cenas fixas (WildsScars._show_town_rects): só os town_rect_count primeiros valem.
bool is_in_town(vec2 point) {
	for (int index = 0; index < town_rect_count; index++) {
		vec4 rect = town_rects[index];

		if (all(greaterThan(point, rect.xy)) && all(lessThan(point, rect.zw))) {
			return true;
		}
	}
	return false;
}


void fragment() {
	float camera_distance = length(world_position - CAMERA_POSITION_WORLD);

	if (hole_radius > 0.0 && distance(world_position.xz, hole_center.xz) < hole_radius) {
		discard;
	}

	if (is_cut_out(world_position.xz) && !is_in_town(world_position.xz)) {
		discard;
	}

	float mountain_share = mountain_detail_share(camera_distance);

	vec3 up = chiselled_normal(
		world_position, world_normal, CAMERA_POSITION_WORLD - world_position
	);
	vec3 lean;

	ALBEDO = wilds_ground_albedo(
		world_position, up, world_normal, COLOR, camera_distance, lean
	);

	if (mountain_share > 0.0 || dot(lean, lean) > 0.0 || dot(up, world_normal) < 0.9999) {
		vec3 relief = mountain_relief_normal(world_position, up, mountain_share) + lean;

		NORMAL = (VIEW_MATRIX * vec4(normalize(relief), 0.0)).xyz;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
