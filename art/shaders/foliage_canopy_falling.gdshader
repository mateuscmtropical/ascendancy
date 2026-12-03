shader_type spatial;
render_mode cull_disabled;

// A mesma folhagem numa árvore que o vento da explosão está derrubando (WildsFallingBatch).
#define TREE_FALLS
#include "res://art/shaders/foliage_canopy.gdshaderinc"
