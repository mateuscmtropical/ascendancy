shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;

#define WOUND_SEE_THROUGH
#include "res://art/shaders/black_wound_skin.gdshaderinc"
