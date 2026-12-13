shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

// A marca do golpe no corpo do bicho (BlowMark), por cima do material dele (material_overlay):
// vermelha com miolo claro, para ler em bicho escuro ou vermelho. Risco: a faixa do corpo a menos
// de half_width do plano que a lâmina varreu (center, normal), afinando até reach de center.
// Mancha (normal zero): um disco de raio reach em center. Tudo no espaço do mundo.

uniform vec3 center = vec3(0.0);
uniform vec3 normal = vec3(0.0);
uniform float reach = 1.0;
uniform float half_width = 0.05;
// 1 quando o golpe chega, 0 apagada.
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 edge_color : source_color = vec3(0.86, 0.04, 0.03);
uniform vec3 core_color : source_color = vec3(1.0, 0.86, 0.72);

varying vec3 world_position;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	vec3 offset = world_position - center;
	// 0 no miolo da marca, 1 na borda dela.
	float spread = max(abs(dot(offset, normal)) / half_width, length(offset) / reach);
	float alpha = (1.0 - smoothstep(0.7, 1.0, spread)) * strength;

	if (alpha <= 0.001) {
		discard;
	}

	ALBEDO = mix(edge_color, core_color, 1.0 - smoothstep(0.2, 0.55, spread));
	ALPHA = alpha;
}
