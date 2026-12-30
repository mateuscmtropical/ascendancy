shader_type spatial;
// Chão de cratera no mundo gerado (WildsScars): o BlastGround com a cor do chão dos pedaços por
// baixo do queimado, para a emenda com o chão em volta não aparecer. A cor do bioma vem de
// base_color_texture, um texel por vértice dos pedaços (a mesma grade de base_height_texture).
// Na pegada das cenas fixas (town_rects) ele não aparece: lá fica o chão da cena.

#include "res://art/shaders/blast_ground_layers.gdshaderinc"
#include "res://art/shaders/wilds_ground_color.gdshaderinc"

uniform sampler2D base_color_texture : repeat_disable, filter_linear;
uniform vec4 town_rects[4];
uniform int town_rect_count = 0;

varying vec3 world_position;
varying vec3 world_normal;
varying vec2 sample_uv;
varying vec2 base_uv;

void vertex() {
	VERTEX.y = surface_height(UV);
	NORMAL = surface_normal(UV);
	sample_uv = texel_uv(UV, sample_count);
	base_uv = texel_uv(UV, base_sample_count);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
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
	if (is_in_town(world_position.xz)) {
		discard;
	}

	vec2 mask = texture(mask_texture, sample_uv).rg;

	// No paredão que a explosão abre numa montanha aparece a rocha viva, não terra queimada.
	mask.r *= smoothstep(0.45, 0.75, world_normal.y);
	vec4 ground_color = texture(base_color_texture, base_uv);
	vec3 lean;
	vec3 grass = wilds_ground_albedo(
		world_position, world_normal, world_normal, ground_color,
		length(world_position - CAMERA_POSITION_WORLD), lean
	);
	vec3 emission;

	ALBEDO = burnt_ground(grass, world_position.xz, mask, emission);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
	EMISSION = emission;
}
