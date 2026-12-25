shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Fio de luz da lasca da corrente (RoadSplinter): uma folha em pé virada para a câmera, com um
// miolo aceso fino e um clarão que se apaga para os lados, para o céu e no pé. De longe o fio
// engrossa, para se ver do outro lado do vale; de perto quase some, e o que se vê é a lasca.

uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.38);
uniform float strength = 1.0;
/* Metros: aqui para perto o fio vai sumindo; daqui para longe ele engrossa. */
uniform float near_fade = 26.0;
uniform float far_from = 90.0;

varying float how_far;


void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec2 toward = CAMERA_POSITION_WORLD.xz - foot.xz;
	float reach = max(length(toward), 0.001);
	vec2 aside = vec2(toward.y, -toward.x) / reach;

	how_far = reach;
	VERTEX.xz = aside * VERTEX.x * (1.0 + smoothstep(far_from, far_from * 4.0, reach) * 1.6);
}


void fragment() {
	// Com MSAA a UV passa da beirada, e negativo em pow vira NaN.
	float up = clamp(1.0 - UV.y, 0.0, 1.0);
	float side = min(abs(UV.x * 2.0 - 1.0), 1.0);
	float sway = sin(up * 34.0 - TIME * 1.1) * 0.012 + sin(up * 90.0 - TIME * 2.3) * 0.006;
	float aside = (UV.x * 2.0 - 1.0 + sway) / 0.07;
	float core = exp(-aside * aside);
	float halo = pow(1.0 - side, 3.0) * 0.16;
	float motes = 0.8 + 0.2 * sin(up * 210.0 - TIME * 5.0 + side * 6.0);
	float sky = pow(1.0 - up, 1.8) * smoothstep(0.0, 0.012, up);
	float close = mix(0.22, 1.0, smoothstep(6.0, near_fade * 2.0, how_far));

	ALBEDO = mix(tint, vec3(1.0, 0.95, 0.85), core * 0.6) * strength * (core + halo) * motes * sky * close;
	ALPHA = 1.0;
}
