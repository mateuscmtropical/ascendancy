shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Névoa baixa: quad que gira só em volta do eixo de pé, com a borda roída por ruído que anda devagar. Some
// aos poucos onde encosta no chão ou numa casa e quando a câmera entra nela, para nunca mostrar o corte.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 mist_color : source_color = vec3(0.86, 0.9, 0.94);
uniform float density = 0.4;
uniform float amount = 1.0;
uniform float soft_depth = 9.0;
uniform vec2 near_fade = vec2(4.0, 30.0);
uniform vec2 drift = vec2(0.006, 0.0015);

varying float seed;
varying float sway;


void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 to_camera = CAMERA_POSITION_WORLD - center;

	to_camera.y = 0.0;
	to_camera = normalize(to_camera + vec3(0.0001, 0.0, 0.0));
	seed = INSTANCE_CUSTOM.x;
	sway = INSTANCE_CUSTOM.y;

	float grown = length(MODEL_MATRIX[1].xyz);
	mat4 facing = mat4(
			vec4(cross(vec3(0.0, 1.0, 0.0), to_camera) * grown, 0.0),
			vec4(0.0, grown, 0.0, 0.0),
			vec4(to_camera * grown, 0.0),
			vec4(center, 1.0));

	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}


void fragment() {
	vec2 from_center = (UV - 0.5) * 2.0;
	float edge = 1.0 - length(from_center);

	if (edge <= 0.0) {
		discard;
	}

	vec2 moving = UV * vec2(0.9, 0.35) + vec2(seed, sway) * 7.0 + drift * TIME;
	float billow = texture(noise_texture, moving).r * 0.65
			+ texture(noise_texture, moving * 2.3 - drift * TIME * 1.7).r * 0.35;
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float alpha = smoothstep(0.0, 0.75, edge) * smoothstep(0.2, 0.75, billow);

	alpha *= smoothstep(0.0, soft_depth, gap) * smoothstep(near_fade.x, near_fade.y, -VERTEX.z);
	ALBEDO = mist_color;
	ALPHA = alpha * density * amount;
}
