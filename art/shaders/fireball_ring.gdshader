shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A ring of the fireball's charge level (FireballRings): a thin hoop of light with two bright heads
// running round it, each dragging a tail, so it reads as fire in a circle and not as a wire.

uniform float energy = 1.5;
// How much of what is behind it hides: light alone turned white on a pale sky.
uniform float cover = 0.8;
uniform float head_count = 2.0;
uniform float run_speed = 1.3;
instance uniform vec4 ring_color : source_color = vec4(1.0, 0.45, 0.12, 1.0);


void fragment() {
	float run = fract(UV.x * head_count - TIME * run_speed);
	float head = run * run * run;

	float light = 0.12 + 0.88 * head;

	ALBEDO = mix(ring_color.rgb, vec3(1.0, 0.97, 0.9), head * head * 0.6) * energy * light;
	ALPHA = light * cover;
}
