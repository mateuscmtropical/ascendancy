shader_type spatial;
// The white of a blow on a creature (CreatureBody, material_overlay): a thin even veil plus a bright
// edge that keeps the shape. A flat white overlay turned the goblin into a white cut-out for a few
// frames (review of 2026-12-13); the edge glow reads as "hit" and the body still shows through.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

// The pale steel of a blow held on the shield; white for one taken.
uniform vec3 tint : source_color = vec3(1.0);
uniform float veil = 0.38;
// Over 1 the white passes the glow threshold of the world.
uniform float glow = 1.7;
uniform float edge = 0.75;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);

	ALBEDO = tint * glow;
	ALPHA = clamp(veil + edge * pow(1.0 - facing, 2.0), 0.0, 1.0);
}
