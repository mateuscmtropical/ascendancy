shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, specular_disabled;

// Fuligem por cima de qualquer material (material_overlay de um pedaço quebrável). Custa um
// segundo desenho da malha: só para o material que não tem versão com a fuligem dentro
// (SootyMaterials).
#include "res://art/shaders/soot.gdshaderinc"

varying vec3 object_position;


void vertex() {
	object_position = VERTEX;
}


void fragment() {
	ALBEDO = soot_color;
	ROUGHNESS = 1.0;
	ALPHA = soot_cover(object_position);
}
