shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Faísca riscada de partícula: tira fina ao longo do eixo Y da partícula (a velocidade, com
// particle_flag_align_y), aberta de frente para a câmera; cabeça clara e cauda da cor da partícula.

uniform vec3 core_color : source_color = vec3(1.0, 0.92, 0.65);
uniform float energy = 4.0;

varying vec4 tint;


void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 along = MODEL_MATRIX[1].xyz;
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - center);
	vec3 across = normalize(cross(normalize(along), to_camera)) * length(MODEL_MATRIX[0].xyz);
	vec3 world_vertex = center + across * VERTEX.x + along * VERTEX.y;

	tint = COLOR;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_vertex, 1.0)).xyz;
}


void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float along = 1.0 - UV.y;
	float streak = across * across * smoothstep(0.0, 0.25, along) * smoothstep(1.0, 0.7, along);

	ALBEDO = mix(tint.rgb, core_color, along * along) * energy;
	ALPHA = streak * tint.a;
}
