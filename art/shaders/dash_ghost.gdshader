shader_type spatial;
// Eco translúcido do dash do herói (DashTrail): silhueta aérea com borda luminosa fresnel que
// esmaece depressa atrás do arrancão, como no Devil May Cry 5 (Trickster) e no Genshin Impact.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 edge_color : source_color = vec3(0.82, 0.94, 1.0);
uniform vec3 core_color : source_color = vec3(0.42, 0.68, 0.96);
uniform float rim_power = 2.1;
uniform float peak_alpha = 0.52;
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	float alpha = clamp((0.2 + 0.8 * rim) * peak_alpha * fade, 0.0, 1.0);

	ALBEDO = mix(core_color, edge_color, rim);
	ALPHA = alpha;
}
