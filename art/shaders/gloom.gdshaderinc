// The plants seen from inside a GloomZone: grey and dark like the place, not the green of a clear day.
global uniform float gloom_amount;

const vec3 GLOOM_TINT = vec3(0.3, 0.33, 0.38);
const float GLOOM_SHARE = 0.92;


vec3 in_gloom(vec3 plant) {
	return mix(plant, dot(plant, vec3(0.3, 0.59, 0.11)) * GLOOM_TINT, gloom_amount * GLOOM_SHARE);
}
