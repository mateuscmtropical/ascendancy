// O estado do céu que os outros incluem (features/sky/day_night_cycle.gd e storm.gd escrevem).
#ifndef SKY_STATE
#define SKY_STATE
// 0 de dia, 1 de noite.
global uniform float night_glow;
// Tempestade (Storm): 0 céu aberto, 1 nuvem preta fechada.
global uniform float storm_amount;
// Aponta para longe do sol.
global uniform vec3 sun_direction;

// 1 na hora dourada: sol baixo e inteiro no céu (a mesma conta de SkyPalette e sky.gdshader).
float golden_hour() {
	return smoothstep(0.44, 0.16, -sun_direction.y) * smoothstep(-0.14, 0.02, -sun_direction.y);
}


// Por quanto multiplicar relva e copas na hora dourada: a luz mel puxava o verde para o oliva.
vec3 golden_green() {
	return mix(vec3(1.0), vec3(1.06, 1.2, 0.96), golden_hour());
}
#endif
