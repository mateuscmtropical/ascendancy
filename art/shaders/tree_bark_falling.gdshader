shader_type spatial;
render_mode cull_disabled;

// Tronco, fruta e miolo da copa de uma árvore caindo (WildsFallingGroup): a mesma conta do material
// padrão do motor que a árvore em pé usa, mais a queda.
#define TREE_FALLS
#define DISTANCE_FADE
#include "res://art/shaders/tree_fall.gdshaderinc"
#include "res://art/shaders/distance_fade.gdshaderinc"

uniform sampler2D albedo_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform float normal_depth = 0.0;
uniform float roughness = 1.0;
uniform float specular = 0.5;


void vertex() {
	mat4 placed = fallen_matrix(MODEL_MATRIX, INSTANCE_CUSTOM);
	vec3 ignored = vec3(0.0);

	fall_with_tree(MODEL_MATRIX, placed, ignored, TANGENT);
	ignored = vec3(0.0);
	fall_with_tree(MODEL_MATRIX, placed, ignored, BINORMAL);
	fall_with_tree(MODEL_MATRIX, placed, VERTEX, NORMAL);
	distance_fade = fade_left(CAMERA_POSITION_WORLD, placed[3].xyz);
}


void fragment() {
	if (is_faded(distance_fade, FRAGCOORD.xy)) {
		discard;
	}

	ALBEDO = texture(albedo_texture, UV).rgb * albedo_color.rgb;
	ALBEDO *= use_vertex_color ? COLOR.rgb : vec3(1.0);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
}
