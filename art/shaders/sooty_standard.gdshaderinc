// O material padrão do motor das cascas, frutas, pedras e pináculos (cor, textura, cor do vértice,
// relevo, aspereza e textura pelos três lados), com a fuligem dentro. Incluído por
// sooty_standard.gdshader e sooty_standard_two_sided.gdshader; SootyMaterials copia os valores.
#include "res://art/shaders/soot.gdshaderinc"

uniform sampler2D albedo_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform float normal_depth = 0.0;
uniform float roughness = 1.0;
uniform float specular = 0.5;
// Textura lida pelos três lados do modelo (sem UV), na escala texture_scale.
uniform bool is_triplanar = false;
uniform vec3 texture_scale = vec3(1.0);

varying vec3 soot_position;
varying vec3 triplanar_weights;
varying vec3 triplanar_position;


vec4 triplanar_texture(sampler2D image, vec3 weights, vec3 position) {
	vec4 sampled = texture(image, position.xy) * weights.z;

	sampled += texture(image, position.xz) * weights.y;
	sampled += texture(image, position.zy * vec2(-1.0, 1.0)) * weights.x;

	return sampled;
}


void vertex() {
	soot_position = VERTEX;
	// Como o StandardMaterial3D: a escala da textura vale também fora do triplanar.
	UV *= texture_scale.xy;

	if (is_triplanar) {
		vec3 facing = abs(NORMAL);

		TANGENT = normalize(vec3(0.0, 0.0, -1.0) * facing.x + vec3(1.0, 0.0, 0.0) * (facing.y + facing.z));
		BINORMAL = normalize(vec3(0.0, 1.0, 0.0) * (facing.x + facing.z) + vec3(0.0, 0.0, -1.0) * facing.y);
		triplanar_weights = facing / max(facing.x + facing.y + facing.z, 1e-5);
		triplanar_position = VERTEX * texture_scale * vec3(1.0, -1.0, 1.0);
	}
}


void fragment() {
	vec4 texel = is_triplanar
			? triplanar_texture(albedo_texture, triplanar_weights, triplanar_position)
			: texture(albedo_texture, UV);
	vec3 relief = is_triplanar
			? triplanar_texture(normal_texture, triplanar_weights, triplanar_position).rgb
			: texture(normal_texture, UV).rgb;
	// A camada de fuligem só pintava a face da frente.
	float soot = FRONT_FACING ? soot_cover(soot_position) : 0.0;

	texel.rgb *= use_vertex_color ? COLOR.rgb : vec3(1.0);
	ALBEDO = mix(texel.rgb * albedo_color.rgb, soot_color, soot);
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(roughness, 1.0, soot);
	// O brilho do material cai com o quadrado deste número: a raiz o faz cair na medida da fuligem.
	SPECULAR = specular * sqrt(1.0 - soot);
	METALLIC = 0.0;
}
