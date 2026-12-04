shader_type spatial;
render_mode cull_disabled;

// A mesma folhagem numa árvore que o vento da explosão está derrubando (WildsFallingGroup).
#define TREE_FALLS
#define DISTANCE_FADE
#include "res://art/shaders/foliage_canopy.gdshaderinc"
