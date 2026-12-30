shader_type spatial;
// Eco translúcido (afterimage) do dash estilo DMC5 Trickster / Genshin Impact: miolo azul-índigo
// profundo com borda fresnel ciano-elétrico vibrante para destacar com clareza tanto contra céu e
// areia claros quanto em masmorras escuras.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 edge_color : source_color = vec3(0.38, 0.94, 1.0);
uniform vec3 core_color : source_color = vec3(0.05, 0.16, 0.42);
uniform float rim_power = 1.65;
uniform float peak_alpha = 0.86;
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	float alpha = clamp((0.46 + 0.54 * rim) * peak_alpha * fade, 0.0, 1.0);

	ALBEDO = mix(core_color, edge_color, rim);
	ALPHA = alpha;
}
