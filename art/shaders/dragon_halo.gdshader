shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

#include "dragon_path.gdshaderinc"

// O clarão em volta do dragão de energia: uma casca inchada do corpo, só a parte de trás dela, que o
// próprio corpo tampa. Sobra a luz vazando do contorno, forte junto dele e sumindo para fora.

uniform vec3 halo_color : source_color = vec3(1.0, 0.55, 0.1);
uniform float halo_energy = 0.9;
uniform float halo_metres = 2.2;

varying float left_to_burn;


void vertex() {
	left_to_burn = piece_start - VERTEX.z - burnt_distance;
	sway_whiskers(VERTEX);
	open_jaw(1.0 - COLOR.r, VERTEX, NORMAL, TANGENT);
	bend_along_path(UV2.x + piece_start, VERTEX, NORMAL, TANGENT);
	// O que ainda não saiu do portal está encolhido num ponto: não incha.
	VERTEX += NORMAL * halo_metres * smoothstep(0.0, 2.0, head_distance - UV2.x - piece_start);
}


void fragment() {
	// NORMAL já vem virada para quem olha (face de trás).
	float depth = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);

	ALBEDO = halo_color * halo_energy * depth * depth * step(0.0, left_to_burn);
}
