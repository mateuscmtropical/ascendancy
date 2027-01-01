shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// O que sai do aro da porta de luz (KeepPortal): línguas que largam dele e sobem, e o clarão em
// volta, no plano da porta. reach diz quantas vezes o vão o cartão tem de lado.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0, 0.56, 0.16);
uniform vec2 reach = vec2(1.8, 1.6);
uniform float energy = 1.25;

instance uniform float flare : hint_range(0.0, 1.0) = 0.0;


void fragment() {
	vec2 at = (UV - 0.5) * vec2(2.0, -2.0) * reach;
	// As línguas sobem: o de cima vem de mais embaixo do aro.
	vec2 risen = at - vec2(0.0, max(length(at) - 1.0, 0.0) * 0.55);
	float away = length(risen);
	float turn = atan(risen.y, risen.x) / TAU;
	float licks = texture(noise_texture, vec2(turn * 5.0 - TIME * 0.16, away * 0.7 - TIME * 0.62)).r * 0.6
			+ texture(noise_texture, vec2(turn * 11.0 + TIME * 0.1, away * 1.2 - TIME * 1.05)).r * 0.4;
	float out_of = max(away - 1.0, 0.0);
	float tongue = smoothstep(0.36 + out_of * 1.1, 0.62 + out_of * 1.1, licks) * exp(-out_of * 2.6);
	float halo = exp(-out_of * 4.2) * 0.4;
	float within = exp(-max(1.0 - away, 0.0) * 9.0);
	float rim = step(1.0, away) * (tongue + halo) + step(away, 1.0) * within * 0.5;
	float side = smoothstep(0.04, 0.35, abs(dot(NORMAL, VIEW)));
	// Some antes da beira do cartão, em roda: pelos lados, o retângulo dele aparecia no salão escuro.
	float border = smoothstep(1.0, 0.56, length(UV - 0.5) * 2.0);

	ALBEDO = mix(tint, vec3(1.0, 0.86, 0.6), tongue * 0.45) * rim * energy * (1.0 + flare * 2.0)
			* side * border;
}
