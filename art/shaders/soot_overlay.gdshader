shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, specular_disabled;

// Fuligem por cima de qualquer material (material_overlay de um pedaço quebrável): mancha preta
// roída por ruído no espaço do objeto, mais fechada quanto maior o scorch do pedaço.

uniform vec3 soot_color : source_color = vec3(0.035, 0.03, 0.03);
uniform float blotch_scale = 2.6;
instance uniform float scorch : hint_range(0.0, 1.0) = 0.0;

varying vec3 object_position;


float hash(vec3 point) {
	return fract(sin(dot(point, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}


float value_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 local = fract(point);
	vec3 smooth_local = local * local * (3.0 - 2.0 * local);
	float bottom = mix(
			mix(hash(cell), hash(cell + vec3(1, 0, 0)), smooth_local.x),
			mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), smooth_local.x),
			smooth_local.y);
	float top = mix(
			mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), smooth_local.x),
			mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), smooth_local.x),
			smooth_local.y);

	return mix(bottom, top, smooth_local.z);
}


void vertex() {
	object_position = VERTEX;
}


void fragment() {
	float blotch = value_noise(object_position * blotch_scale) * 0.65
			+ value_noise(object_position * blotch_scale * 3.1) * 0.35;
	float cover = smoothstep(1.0 - scorch * 1.25, 1.15 - scorch * 0.9, blotch + scorch * 0.35);

	ALBEDO = soot_color;
	ROUGHNESS = 1.0;
	ALPHA = cover * min(scorch * 1.6, 0.85);
}
