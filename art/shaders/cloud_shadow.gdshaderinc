// A sombra das nuvens que passa devagar pelo campo: manchas de uns duzentos metros, de borda macia, iguais
// no chão, no capim e nas copas. Some de noite e debaixo do temporal, que já escurece tudo.
#include "res://art/shaders/sky_state.gdshaderinc"

const vec3 CLOUD_SHADE = vec3(0.56, 0.68, 0.8);


// Por quanto multiplicar a cor do que está em at (x e z do mundo).
vec3 cloud_shade(vec2 at) {
	vec2 spot = at * 0.0062 + TIME * vec2(0.007, 0.0045);
	float cloud = sin(spot.x * 1.9 + 1.7 * sin(spot.y * 1.6)) * cos(spot.y * 2.1 + 1.4 * sin(spot.x * 1.1));

	cloud += 0.3 * sin(spot.x * 6.1 + spot.y * 3.7 + 2.0 * sin(spot.y * 4.3));

	return mix(vec3(1.0), CLOUD_SHADE, smoothstep(0.22, 0.62, cloud) * (1.0 - night_glow) * (1.0 - storm_amount));
}
