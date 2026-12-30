shader_type spatial;
// Eco translúcido do dash do herói (DashTrail): miolo azul-ardósia com borda fresnel ciano para
// manter leitura nítida tanto contra céu/areia claros quanto em masmorras escuras, sem exagero.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 edge_color : source_color = vec3(0.42, 0.84, 1.0);
uniform vec3 core_color : source_color = vec3(0.1, 0.24, 0.44);
uniform float rim_power = 1.8;
uniform float peak_alpha = 0.74;
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	float alpha = clamp((0.36 + 0.64 * rim) * peak_alpha * fade, 0.0, 1.0);

	ALBEDO = mix(core_color, edge_color, rim);
	ALPHA = alpha;
}
