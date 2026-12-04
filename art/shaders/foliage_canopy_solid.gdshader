shader_type spatial;
render_mode cull_disabled;

// Miolo maciço das copas velhas: sem recorte, a placa descarta o que ele esconde antes de pintar.
#define SOLID_LEAVES
#include "res://art/shaders/foliage_canopy.gdshaderinc"
