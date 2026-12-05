shader_type spatial;
render_mode cull_disabled;

// Miolo maciço da copa queimada que voa: sem recorte e com a fuligem dentro.
#define SOLID_LEAVES
#define SOOTY
#include "res://art/shaders/foliage_canopy.gdshaderinc"
