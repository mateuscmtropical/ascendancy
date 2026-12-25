// O estado do céu que os outros incluem (features/sky/day_night_cycle.gd e storm.gd escrevem).
#ifndef SKY_STATE
#define SKY_STATE
// 0 de dia, 1 de noite.
global uniform float night_glow;
// Tempestade (Storm): 0 céu aberto, 1 nuvem preta fechada.
global uniform float storm_amount;
// Aponta para longe do sol.
global uniform vec3 sun_direction;
#endif
