shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled;

// A chama de uma vela dos salões (tools_src/build_dungeon_kit_hearth.py): uma gota que dança. A cor do vértice não é
// cor: vermelho é a altura na chama (0 no pavio, 1 na ponta) e azul a semente da vela. No meio é clara, na beira laranja
// e macia; ao pé do pavio quase não se vê.

uniform vec3 edge_color : source_color = vec3(1.0, 0.42, 0.06);
uniform vec3 core_color : source_color = vec3(1.0, 0.86, 0.50);
uniform float energy = 2.2;
// Quanto a ponta anda e estica, em metros.
uniform float sway = 0.012;
uniform float stretch = 0.014;


void vertex() {
	float seed = COLOR.b * 40.0;
	float high = COLOR.r * COLOR.r;
	float slow = sin(TIME * 1.7 + seed) * sin(TIME * 0.9 + seed * 2.3);

	VERTEX.x += high * sway * (slow + 0.35 * sin(TIME * 9.0 + seed * 3.1));
	VERTEX.z += high * sway * (sin(TIME * 1.3 + seed * 1.7) + 0.35 * sin(TIME * 7.6 + seed));
	VERTEX.y += COLOR.r * stretch * (0.6 * sin(TIME * 6.3 + seed) + 0.4 * sin(TIME * 11.0 + seed * 2.0));
}


void fragment() {
	float height = COLOR.r;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float core = smoothstep(0.15, 0.8, facing) * smoothstep(0.02, 0.35, height);
	float cover = smoothstep(0.0, 0.45, facing) * smoothstep(0.0, 0.2, height);

	ALBEDO = mix(edge_color, core_color, core) * energy * (0.35 + 0.65 * smoothstep(0.0, 0.3, height));
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = cover * 0.92;
}
