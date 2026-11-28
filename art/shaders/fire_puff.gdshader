shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Novelo de fogo de partícula: quad virado para a câmera, borda macia roída por ruído. Nasce quente
// (miolo claro pela heat_ramp), esfria com a idade da partícula e vira fumaça escura antes de sumir.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D heat_ramp : repeat_disable, source_color;
uniform vec3 smoke_color : source_color = vec3(0.07, 0.055, 0.05);
uniform float energy = 1.3;
// Quantas vezes a partícula esfria até o fim da vida (2 = já é fumaça na metade).
uniform float cooling = 1.8;
uniform float density = 0.92;

varying float life;
varying float seed;
varying vec4 tint;


void vertex() {
	mat4 facing_camera = mat4(
			normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]) * length(MODEL_MATRIX[2]),
			MODEL_MATRIX[3]);

	life = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.x;
	tint = COLOR;
	MODELVIEW_MATRIX = VIEW_MATRIX * facing_camera;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	vec2 noise_uv = UV * 0.7 + vec2(seed * 0.61, seed * 0.23 - TIME * 0.18);
	float coarse = texture(noise_texture, noise_uv).r;
	float fine = texture(noise_texture, noise_uv * 2.6 + vec2(0.37, -TIME * 0.11)).r;
	float billow = coarse * 0.65 + fine * 0.35;
	float edge_distance = length((UV - 0.5) * 2.0);
	float body = 1.0 - edge_distance - billow * 0.8 * (0.45 + life);
	float warmth = 1.0 - life * cooling;
	float heat = clamp(warmth * (0.5 + body * 1.1) + (billow - 0.5) * 0.45, 0.0, 1.0);
	vec3 fire = texture(heat_ramp, vec2(heat, 0.5)).rgb * energy * (0.35 + heat);
	// A fumaça pega um resto de luz por cima, para o novelo ter volume.
	vec3 smoke = smoke_color * (0.75 + (1.0 - UV.y) * 0.7 + billow * 0.4);

	ALBEDO = mix(smoke, fire, smoothstep(0.02, 0.3, heat)) * tint.rgb;
	ALPHA = smoothstep(0.0, 0.32, body) * density * tint.a * (1.0 - 0.45 * smoothstep(0.3, 1.0, life));
}
