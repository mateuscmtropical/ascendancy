shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://art/shaders/bolt_facing.gdshaderinc"

// Raio elétrico num quad em pé (UV.y de baixo para cima), virado para a câmera só em volta do eixo
// vertical. A cada strike_rate por segundo o raio sorteia novo traçado e se acende ou não (chance
// por charge), então nunca dois quadros iguais em sequência. Tronco quente quase branco, galho fino
// e brilho largo violeta; cor HDR para o glow.

uniform vec3 glow_color : source_color = vec3(0.62, 0.32, 1.0);
uniform vec3 core_color : source_color = vec3(0.92, 0.88, 1.0);
uniform float energy = 3.5;
uniform float strike_rate = 11.0;
uniform float wander = 0.18;
instance uniform float charge = 0.0;
instance uniform float seed = 0.0;

float hash(float value) {
	return fract(sin(value * 91.3458) * 47453.5453);
}

float noise(float value) {
	float cell = floor(value);
	float along = fract(value);
	return mix(hash(cell), hash(cell + 1.0), along * along * (3.0 - 2.0 * along)) * 2.0 - 1.0;
}

float path(float height, float strike) {
	float offset = noise(height * 3.0 + strike * 17.0) * 0.6;

	offset += noise(height * 9.0 + strike * 31.0) * 0.28;
	offset += noise(height * 27.0 + strike * 53.0) * 0.12;
	// As pontas ficam presas: o raio sai e chega nos círculos.
	return offset * wander * sin(height * PI);
}

void vertex() {
	vec3 to_camera = INV_VIEW_MATRIX[3].xyz - NODE_POSITION_WORLD;
	vec3 side = bolt_side(to_camera, INV_VIEW_MATRIX[0].xyz);
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 world = NODE_POSITION_WORLD + side * VERTEX.x * scale.x + vec3(0.0, VERTEX.y * scale.y, 0.0);

	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float strike = floor(TIME * strike_rate + seed * 13.0) + seed * 101.0;
	float lit = step(hash(strike * 0.37), mix(0.15, 0.85, charge));
	float height = UV.y;
	float trunk = abs(UV.x - 0.5 - path(height, strike));
	float fork_start = hash(strike + 3.0) * 0.6 + 0.1;
	float fork_height = clamp((height - fork_start) / 0.35, 0.0, 1.0);
	float fork_side = (hash(strike + 5.0) - 0.5) * 0.5 * fork_height;
	float fork = abs(UV.x - 0.5 - path(height, strike + 7.0) - fork_side);
	float fork_lit = step(fork_start, height) * (1.0 - fork_height);
	float core = 1.0 - smoothstep(0.004, 0.012, trunk);
	float glow = exp(-trunk * 70.0) * 0.6 + exp(-fork * 90.0) * 0.4 * fork_lit;
	float flash = 0.75 + 0.25 * hash(floor(TIME * 60.0) + seed);

	ALBEDO = (core_color * (core + (1.0 - smoothstep(0.003, 0.008, fork)) * fork_lit * 0.7)
		+ glow_color * glow) * energy * lit * flash * charge;
}
