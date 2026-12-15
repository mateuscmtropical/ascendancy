shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Clarão do começo de uma magia (corte em CleaveEffect, estouro da bola de fogo): disco branco
// virado para a câmera com um risco horizontal comprido; halo_color dá o tom, core_color o miolo e
// brightness o quanto passa do branco (baixo deixa a cor saturada em vez de estourar).

uniform vec3 halo_color : source_color = vec3(0.55, 0.88, 1.0);
uniform vec3 core_color : source_color = vec3(1.0);
uniform float brightness = 1.8;
// The thin horizontal streak through the flash (0 = none).
uniform float streak_strength = 1.0;
// Metros em que o clarão some macio ao encostar no que está atrás dele: nada corta seco.
uniform float depth_fade_distance = 0.5;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform float strength = 0.0;


// 0 encostado na cena atrás do pixel, 1 a depth_fade_distance ou mais à frente dela.
float soft_depth_fade(vec2 screen_uv, float view_depth, mat4 inverse_projection) {
	float scene_depth = texture(depth_texture, screen_uv).r;
	vec4 scene_point = inverse_projection * vec4(screen_uv * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + view_depth;

	return smoothstep(0.0, depth_fade_distance, behind);
}


void vertex() {
	mat4 facing_camera = mat4(
			normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]) * length(MODEL_MATRIX[2]),
			MODEL_MATRIX[3]);

	MODELVIEW_MATRIX = VIEW_MATRIX * facing_camera;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.0, 0.45, length(point));
	float streak = (1.0 - smoothstep(0.0, 0.06, abs(point.y))) * (1.0 - smoothstep(0.2, 1.0, abs(point.x)));

	ALBEDO = mix(halo_color, core_color, core) * brightness;
	ALPHA = clamp(core * 1.4 + streak * streak_strength, 0.0, 1.0) * strength
			* soft_depth_fade(SCREEN_UV, VERTEX.z, INV_PROJECTION_MATRIX);
}
