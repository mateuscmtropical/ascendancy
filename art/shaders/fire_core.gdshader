shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;

// Miolo da explosão: esfera de luz sem contorno (some na silhueta), encaroçada e roída por ruído;
// life (0 a 1) esfria do claro para o laranja e apaga.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 hot_color : source_color = vec3(1.0, 0.75, 0.35);
uniform vec3 rim_color : source_color = vec3(1.0, 0.3, 0.04);
uniform float energy = 1.5;
instance uniform float life = 0.0;


void vertex() {
	float lump = textureLod(noise_texture, UV * vec2(2.0, 1.0) + vec2(0.0, -TIME * 0.15), 0.0).r;

	VERTEX += NORMAL * (lump - 0.5) * 0.22;
}


void fragment() {
	vec2 noise_uv = UV * vec2(3.0, 1.5) + vec2(TIME * 0.05, -TIME * 0.3);
	float coarse = texture(noise_texture, noise_uv).r;
	float fine = texture(noise_texture, noise_uv * 2.7 + vec2(0.3, -TIME * 0.2)).r;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float body = pow(facing, 1.5) * (0.5 + coarse * 0.8 + fine * 0.3) - life * 0.85;

	ALBEDO = mix(rim_color, hot_color, smoothstep(0.15, 0.8, body)) * energy * (1.0 - life * 0.5);
	ALPHA = smoothstep(0.0, 0.45, body) * (1.0 - smoothstep(0.55, 1.0, life));
}
