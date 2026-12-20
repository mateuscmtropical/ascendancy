shader_type spatial;
// A creature falling inside the fire that killed it (CreatureVanish.show_in_fire, material_overlay):
// its dark shape with an ember edge, drawn after the flames (the material's render_priority), so
// the kill reads through the blast instead of only in the loot list. It still hides behind
// walls and ground: only what writes no depth, fire and smoke, is drawn under it.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 coal : source_color = vec3(0.07, 0.025, 0.015);
uniform vec3 ember : source_color = vec3(1.0, 0.32, 0.06);
instance uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	ALBEDO = mix(coal, ember, rim);
	ALPHA = strength;
}
