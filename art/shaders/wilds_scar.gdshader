shader_type spatial;
// Chão de cratera no mundo gerado (WildsScars): o BlastGround com a cor do chão dos pedaços por
// baixo do queimado, para a emenda com o chão em volta não aparecer. A cor do bioma vem de
// base_color_texture, um texel por vértice dos pedaços (a mesma grade de base_height_texture).

#include "res://art/shaders/blast_ground_layers.gdshaderinc"
#include "res://art/shaders/wilds_ground_color.gdshaderinc"

uniform sampler2D base_color_texture : repeat_disable, filter_linear;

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

void fragment() {
	vec2 mask = texture(mask_texture, sample_uv).rg;
	vec4 ground_color = texture(base_color_texture, base_uv);
	vec3 grass = wilds_ground_albedo(
		world_position, world_normal, ground_color, 0.0, length(world_position - CAMERA_POSITION_WORLD)
	);
	vec3 emission;

	ALBEDO = burnt_ground(grass, world_position.xz, mask, emission);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
	EMISSION = emission;
}
