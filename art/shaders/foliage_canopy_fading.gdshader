shader_type spatial;
render_mode cull_disabled;

// A mesma folhagem onde ela some com a distância (WildsPlantFade).
#define DISTANCE_FADE
#include "res://art/shaders/foliage_canopy.gdshaderinc"
