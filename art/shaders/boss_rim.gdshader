shader_type spatial;
// The lit edge of a boss in a dark hall (BossSheen, next_pass): an additive fresnel, stronger on what
// faces up, as if the braziers and the opening above were behind him. Without it the goblin king was a
// dark shape in front of a dark wall and his blows could not be read (review of 24/12). Rim light on
// the enemy is how Elden Ring and Devil May Cry 5 keep a dark body readable.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.72, 0.42);
uniform float strength = 0.4;
uniform float sharpness = 3.6;
// The even part, so that the front of the body also comes off the wall a little.
uniform float fill = 0.006;

void fragment() {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float above = 0.35 + 0.65 * clamp(dot(NORMAL, up) * 0.6 + 0.4, 0.0, 1.0);

	float edge = clamp(pow(1.0 - facing, sharpness) * strength * above + fill, 0.0, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The additive pass on GL adds RGB directly, including on front-facing polygons.
	ALBEDO = color * edge;
	ALPHA = 1.0;
#else
	ALBEDO = color;
	ALPHA = edge;
#endif
}
