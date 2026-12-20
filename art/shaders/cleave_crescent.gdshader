shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Lâmina do corte (CleaveEffect) em meia-lua: a frente (UV.y = 0) é um fio aceso e o corpo some para
// trás em riscos que correm, pontas varridas para trás e afinando. Num plano deitado é a lâmina vista
// de cima e de lado; num quad em pé, de frente para o rumo, é o arco largo que o jogador vê de
// trás, com a frente para cima.

uniform vec3 core_color : source_color = vec3(0.93, 1.0, 1.0);
uniform vec3 halo_color : source_color = vec3(0.2, 0.7, 1.0);
// Cor do fundo do rastro: mais escura e funda que o halo, dá volume à lâmina contra o céu claro.
uniform vec3 deep_color : source_color = vec3(0.2, 0.7, 1.0);
uniform float energy = 2.6;
// Quanto as pontas ficam para trás do meio e a espessura da lâmina no meio (0 a 2, no quad).
uniform float sweep = 0.9;
uniform float middle = 0.9;
// Largura do fio aceso da frente, em parte da espessura.
uniform float edge_share : hint_range(0.02, 1.0) = 0.22;
// Quanto o corpo atrás do fio aparece (o rastro).
uniform float trail_strength : hint_range(0.0, 1.0) = 0.75;
// Metros em que a lâmina some macia ao encostar no que está atrás dela: nada corta seco.
uniform float depth_fade_distance = 0.6;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform float fade = 0.0;
instance uniform float glow = 1.0;


// 0 encostado na cena atrás do pixel, 1 a depth_fade_distance ou mais à frente dela.
float soft_depth_fade(vec2 screen_uv, float view_depth, mat4 inverse_projection) {
	float scene_depth = texture(depth_texture, screen_uv).r;
	vec4 scene_point = inverse_projection * vec4(screen_uv * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + view_depth;

	return smoothstep(0.0, depth_fade_distance, behind);
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float bend = point.x * point.x;
	float front = -1.0 + sweep * bend;
	float back = front + middle * pow(max(1.0 - bend, 0.0), 0.7);
	float depth = (point.y - front) / max(back - front, 0.001);
	float inside = step(0.0, depth) * step(depth, 1.0) * step(bend, 1.0);
	float edge = 1.0 - smoothstep(0.0, edge_share, depth);
	float trail = pow(1.0 - clamp(depth, 0.0, 1.0), 2.0);
	float streaks = 0.7 + 0.3 * sin(point.x * 37.0 + depth * 9.0 - TIME * 18.0);
	float tips = 1.0 - smoothstep(0.75, 1.0, abs(point.x));

	vec3 body = mix(halo_color, deep_color, smoothstep(edge_share, 1.0, depth));

	ALBEDO = mix(body, core_color, edge) * energy * glow;
	ALPHA = clamp(edge + trail * trail_strength * streaks, 0.0, 1.0) * inside * tips * fade
			* soft_depth_fade(SCREEN_UV, VERTEX.z, INV_PROJECTION_MATRIX);
}
