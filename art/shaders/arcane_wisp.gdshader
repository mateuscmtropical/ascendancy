shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Um fio da luz que sobra do estouro arcano (ArcaneBurst): fica de pé, de frente para a câmera,
// ondula subindo e se apaga do pé para cima, do gelo ao violeta. Partícula: INSTANCE_CUSTOM.x é a
// semente (o ângulo) e .y, a parte da vida que já passou.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(0.72, 0.92, 1.0);
uniform vec3 cold : source_color = vec3(0.36, 0.3, 0.98);
uniform float energy : hint_range(0.0, 8.0) = 2.4;
uniform float cover_share : hint_range(0.0, 1.0) = 0.3;
// A largura do cartão, em partes da altura.
uniform float slimness : hint_range(0.1, 1.0) = 0.55;

varying float life;
varying float seed;


void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 front = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(0.0001, 0.0, 0.0));
	vec3 side = cross(vec3(0.0, 1.0, 0.0), front);

	life = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(side * size * slimness, 0.0),
			vec4(0.0, size, 0.0, 0.0),
			vec4(front * size, 0.0),
			vec4(at, 1.0));
}


void fragment() {
	float high = 1.0 - UV.y;
	float across = UV.x * 2.0 - 1.0;
	// A ponta ondula mais que o pé.
	float sway = texture(noise_texture, vec2(seed * 0.41, high * 0.34 - TIME * 0.42)).r - 0.5;
	float off = abs(across + sway * 1.5 * high);
	float wide = mix(0.5, 0.07, pow(high, 0.7)) * mix(1.0, 0.55, life);
	float thread = pow(smoothstep(wide, 0.0, off), 1.4);
	float grain = texture(noise_texture, vec2(across * 0.35 + seed, high * 0.55 - TIME * 0.8)).r;
	float worn = smoothstep(life * 1.25 - 0.3, life * 1.25 + 0.15, high);
	float ragged = smoothstep(0.16 + life * 0.3, 0.5 + life * 0.3, grain);
	float ends = smoothstep(0.0, 0.2, high) * smoothstep(1.0, 0.7, high);
	float cover = thread * worn * ragged * ends * smoothstep(0.0, 0.08, life)
			* smoothstep(1.0, 0.7, life) * smoothstep(1.0, 0.8, off);
	vec3 light = mix(hot, cold, clamp(life * 1.2 + high * 0.25, 0.0, 1.0));

	ALBEDO = light * energy * mix(1.0, 0.45, life) * cover;
	ALPHA = cover * cover_share;
}
