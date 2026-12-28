shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// O fogo frio que corre pela arma da armadura viva antes e durante o golpe (ArmorStrikes): por cima
// do material dela, mais forte no contorno, em línguas que sobem.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.4, 0.68, 1.0);
uniform float energy = 1.5;

instance uniform float heat : hint_range(0.0, 1.0) = 0.0;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.8);
	float tongues = texture(
		noise_texture, vec2(place.x * 2.0 + place.z * 2.0, place.y * 1.6 - TIME * 1.4)
	).r;
	float lit = smoothstep(1.0 - heat, 1.35 - heat, tongues * 0.7 + 0.35);

	ALBEDO = tint * (rim * 1.2 + 0.25) * lit * energy * heat;
}
