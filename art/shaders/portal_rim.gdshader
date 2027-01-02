shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

// O aro da porta de luz (KeepPortal): fogo de ouro que corre em volta e lambe para fora. Desenhado
// num TorusMesh, que nasce deitado: a volta é o ângulo no plano dele.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 ember : source_color = vec3(0.8, 0.26, 0.03);
uniform vec3 gold : source_color = vec3(1.0, 0.62, 0.2);
uniform vec3 white : source_color = vec3(1.0, 0.95, 0.8);
uniform float energy = 2.1;
uniform float tongues = 0.13;

instance uniform float flare : hint_range(0.0, 1.0) = 0.0;

varying float around;


float fire(float turn, float across) {
	return texture(noise_texture, vec2(turn * 4.0 - TIME * 0.42, across + TIME * 0.21)).r * 0.6
			+ texture(noise_texture, vec2(turn * 9.0 - TIME * 0.77, across * 1.7 - TIME * 0.33)).r * 0.4;
}


void vertex() {
	float outward;

	around = atan(VERTEX.z, VERTEX.x) / TAU;
	outward = clamp(dot(normalize(vec3(VERTEX.x, 0.0, VERTEX.z)), NORMAL), -0.35, 1.0);
	VERTEX += NORMAL * (textureLod(noise_texture, vec2(around * 7.0 - TIME * 0.6, TIME * 0.3), 0.0).r - 0.35)
			* tongues * (0.5 + outward) * (1.0 + flare);
}


void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = facing * 0.75 + (fire(around, UV.y) - 0.5) * 1.3 + 0.12 + flare;
	vec3 color = mix(mix(ember, gold, smoothstep(0.1, 0.5, heat)), white, smoothstep(0.55, 0.95, heat));

	ALBEDO = color * energy * (1.0 + flare);
	ALPHA = smoothstep(0.02, 0.3, facing + heat * 0.3);
}
