shader_type spatial;
// Anel de choque / estalo de ar na largada do dash estilo DMC5 / Genshin: expande rápido no ponto
// de impulso anunciando visualmente a arrancada contra qualquer fundo (céu claro ou masmorra).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 inner_color : source_color = vec3(0.86, 0.98, 1.0);
uniform vec3 outer_color : source_color = vec3(0.14, 0.52, 0.92);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.52, 0.74, r) * (1.0 - smoothstep(0.86, 1.0, r));
	float core = smoothstep(0.68, 0.78, r) * (1.0 - smoothstep(0.82, 0.92, r));
	vec3 col = mix(outer_color, inner_color, core);

	ALBEDO = col;
	ALPHA = clamp(ring * 0.92 * fade, 0.0, 1.0);
}
