shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Feixe de luz que desce de uma fenda no teto da caverna: um tronco de cone que some nas bordas, embaixo,
// onde encosta na rocha e perto da câmera, com poeira andando devagar dentro dele.

uniform sampler2D dust_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 shaft_color : source_color = vec3(0.8, 0.88, 1.0);
uniform float strength = 0.22;
uniform float height = 10.0;
uniform vec2 seen_from = vec2(22.0, 38.0);

varying vec3 place;


void vertex() {
	place = VERTEX;
}


void fragment() {
	float down = clamp(0.5 - place.y / height, 0.0, 1.0);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	vec2 drift = vec2(atan(place.x, place.z) * 0.32 + TIME * 0.004, place.y * 0.05 + TIME * 0.012);
	float dust = 0.55 + 0.9 * texture(dust_noise, drift).r;
	// A borda some aos poucos: reta demais, o feixe parecia uma coluna.
	float glow = facing * facing * 1.15 * mix(1.0, 0.12, down) * smoothstep(1.0, 0.75, down);

	// Nasce aos poucos lá em cima: onde o teto é mais alto que o feixe, o topo era um corte reto.
	glow *= smoothstep(0.0, 0.16, down);
	glow *= smoothstep(0.0, 1.6, gap) * smoothstep(0.6, 4.0, -VERTEX.z);
	// De longe, lá de fora, só ele aparecia no escuro da boca, como uma laje branca.
	glow *= 1.0 - smoothstep(seen_from.x, seen_from.y, length(VERTEX));
	ALBEDO = shaft_color * glow * dust * strength;
}
