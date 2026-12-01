shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Lasca de fogo da explosão, desenhada: losango comprido ao longo do eixo Y da partícula (a
// velocidade, com particle_flag_align_y), aberto de frente para a câmera, pontudo nas duas pontas
// e mais largo perto da cabeça; borda dura, miolo amarelo-claro chapado e casca laranja da cor da
// partícula, sem degradê.

uniform vec3 core_color : source_color = vec3(1.0, 0.9, 0.55);
uniform float energy = 2.2;
// Onde a lasca é mais larga, a partir da cabeça (0) até a cauda (1).
uniform float widest_at : hint_range(0.05, 0.95) = 0.3;
// Largura do miolo claro, em fração da largura da lasca.
uniform float core_share : hint_range(0.0, 1.0) = 0.45;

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
	float across = abs(UV.x - 0.5) * 2.0;
	float from_head = UV.y;
	float width = from_head < widest_at
			? from_head / widest_at
			: 1.0 - (from_head - widest_at) / (1.0 - widest_at);
	float inside = width - across;
	float pixel = max(fwidth(inside), 0.001);
	float shard = smoothstep(-pixel, pixel, inside);
	float core = smoothstep(-pixel, pixel, width * core_share - across);

	ALBEDO = mix(tint.rgb, core_color, core) * energy;
	ALPHA = shard * step(0.02, tint.a) * smoothstep(0.0, 0.3, tint.a);
}
