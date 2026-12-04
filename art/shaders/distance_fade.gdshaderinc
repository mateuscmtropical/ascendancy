// Sumiço da planta com a distância (WildsPlantFade), no passe opaco: o do motor manda o grupo inteiro
// para o passe transparente. Só vale com DISTANCE_FADE definido; sem ele nada disto custa.

#ifdef DISTANCE_FADE
#include "res://art/shaders/dither.gdshaderinc"

// Metros da câmera em que a planta começa a sumir e em que já sumiu (sem valor, nunca).
uniform float fade_start = 100000.0;
uniform float fade_end = 100001.0;
// 1 inteira, 0 sumida.
varying flat float distance_fade;


// A câmera do mapa de sombra é a do sol, e quem faz sombra está perto: ali a planta vai inteira.
float fade_left(vec3 camera, vec3 foot) {
	return IN_SHADOW_PASS ? 1.0 : 1.0 - smoothstep(fade_start, fade_end, distance(camera, foot));
}


// O avesso do pontilhado do impostor: a árvore deixa primeiro os pontos em que ele já apareceu.
bool is_faded(float left, vec2 pixel) {
	return left < 0.999 && left <= 1.0 - bayer_4x4(pixel);
}
#endif
