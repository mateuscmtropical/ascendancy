shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// A luz que se fecha sobre o corpo do herói antes de a porta bebê-lo, e que se apaga dele quando ele
// chega ao portão (BodyOfLight). Vai por cima do que ele veste: o corpo continua ali embaixo.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 gold : source_color = vec3(1.0, 0.58, 0.16);
uniform vec3 white : source_color = vec3(1.0, 0.94, 0.78);
uniform float energy = 1.45;
// De onde ela vem, no mundo, e até onde já chegou (m).
uniform vec3 heart = vec3(0.0);
uniform float reached = -1.0;

varying vec3 place;


void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	vec2 cloth = vec2(place.x + place.z, place.y);
	float ragged = texture(noise_texture, cloth * 0.9 + vec2(0.0, -TIME * 0.2)).r
			+ 0.5 * texture(noise_texture, cloth * 2.7 + vec2(TIME * 0.13, 0.0)).r - 0.75;
	float inside = reached - distance(place, heart) + ragged * 0.34;
	float lit = smoothstep(0.0, 0.05, inside);
	// A beira queima mais que o resto: é por ela que se vê a luz andar.
	float front = lit * (1.0 - smoothstep(0.03, 0.2, inside));
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.6);
	float heat = clamp(0.2 + rim * 0.75 + ragged * 0.5 + front, 0.0, 1.0);

	ALBEDO = mix(gold, white, heat) * energy * (0.62 + 0.5 * heat + front);
	ALPHA = lit * clamp(0.9 + front, 0.0, 1.0);
}
