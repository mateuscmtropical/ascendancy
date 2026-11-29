shader_type spatial;
// Chão que a explosão deforma (BlastGround) na cidade: cratera e queimado de
// blast_ground_layers.gdshaderinc por cima do gramado da cidade (T_Lawn a 7 m por ladrilho).

#include "res://art/shaders/blast_ground_layers.gdshaderinc"

uniform sampler2D grass_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float grass_meters_per_tile = 7.0;

varying vec2 ground_position;
varying vec2 sample_uv;

void vertex() {
	VERTEX.y = surface_height(UV);
	NORMAL = surface_normal(UV);
	sample_uv = texel_uv(UV, sample_count);
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 mask = texture(mask_texture, sample_uv).rg;
	vec3 grass = texture(grass_texture, ground_position / grass_meters_per_tile).rgb;
	vec3 emission;

	ALBEDO = burnt_ground(grass, ground_position, mask, emission);
	ROUGHNESS = 0.9;
	EMISSION = emission;
}
