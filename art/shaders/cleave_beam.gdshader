shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Fio de luz da lâmina do corte (CleaveEffect): um quad comprido no X da malha, deitado de lado a
// lado da lâmina, que gira em torno desse eixo para ficar sempre de frente para a câmera, com
// miolo quase branco opaco (aparece contra céu claro), halo colorido em volta e pontas afinando.

uniform vec3 core_color : source_color = vec3(0.93, 1.0, 1.0);
uniform vec3 halo_color : source_color = vec3(0.2, 0.7, 1.0);
uniform float energy = 3.0;
// 0 = barra de espessura igual; 1 = pontas afinando até sumir.
uniform float taper : hint_range(0.0, 1.0) = 0.0;
// Metros em que o fio some macio ao encostar no que está atrás dele: nada corta seco.
uniform float depth_fade_distance = 0.4;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
// Espessura em metros, halo incluído.
instance uniform float thickness = 0.2;
instance uniform float fade = 0.0;
instance uniform float glow = 1.0;

varying float along;
varying float across;


// 0 encostado na cena atrás do pixel, 1 a depth_fade_distance ou mais à frente dela.
float soft_depth_fade(vec2 screen_uv, float view_depth, mat4 inverse_projection) {
	float scene_depth = texture(depth_texture, screen_uv).r;
	vec4 scene_point = inverse_projection * vec4(screen_uv * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + view_depth;

	return smoothstep(0.0, depth_fade_distance, behind);
}


void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[0].xyz);
	vec3 center = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, 0.0, 1.0)).xyz;
	vec3 side = normalize(cross(axis, CAMERA_POSITION_WORLD - center));
	vec3 world_position = center + side * VERTEX.y * thickness;

	along = UV.x;
	across = UV.y * 2.0 - 1.0;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_position, 1.0)).xyz;
}


void fragment() {
	float width = mix(1.0, sin(along * PI), taper);
	float distance_out = abs(across) / max(width, 0.001);
	float core = 1.0 - smoothstep(0.08, 0.3, distance_out);
	float halo = pow(max(1.0 - distance_out, 0.0), 2.0);
	float shimmer = 0.85 + 0.15 * sin(along * 140.0 - TIME * 34.0);

	ALBEDO = mix(halo_color, core_color, core) * energy * glow;
	ALPHA = clamp(core + halo * 0.7 * shimmer, 0.0, 1.0) * fade
			* soft_depth_fade(SCREEN_UV, VERTEX.z, INV_PROJECTION_MATRIX);
}
