shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

// O vulto da assassina viva sumida (ShadowVeil): escuro e quase transparente no meio, um contorno
// frio que o ruído rói e que escorre para cima, como fumaça presa num corpo. Quem procura, acha.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.01, 0.014, 0.028);
uniform vec3 edge : source_color = vec3(0.16, 0.34, 0.8);
uniform float body_alpha = 0.1;
uniform float edge_alpha = 0.62;
uniform float drift = 0.22;
// Quanto dele já se formou (0 a 1).
instance uniform float formed = 1.0;

varying vec3 place;


void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec2 flow = vec2(place.x + place.z, place.y) * 0.55 - vec2(0.0, TIME * drift);
	float smoke = texture(noise_texture, flow).r * 0.65;

	smoke += texture(noise_texture, flow * 2.7 + vec2(0.31, -TIME * drift * 0.8)).r * 0.35;
	rim = pow(rim, 2.4) * smoothstep(0.32, 0.72, smoke);
	ALBEDO = mix(deep, edge, clamp(rim * 1.6, 0.0, 1.0));
	ALPHA = clamp(body_alpha * smoothstep(0.25, 0.7, smoke) + rim * edge_alpha, 0.0, 1.0) * formed;
}
