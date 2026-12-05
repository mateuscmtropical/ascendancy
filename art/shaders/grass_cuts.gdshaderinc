// Faixas que a grama perdeu (WildsGrass.cut_along / burn_along), lidas pela grama de perto
// (grass_blades.gdshader) e pela de longe (far_grass.gdshader): (x, z do começo, x, z do fim) e
// meia largura de cada uma. Meia largura negativa = faixa queimada pela bola de fogo: pontas
// redondas e beira em ondas.
const int MAX_CUTS = 32;
const float CUT_EDGE = 0.35;
uniform vec4 cut_lines[MAX_CUTS];
uniform float cut_half_widths[MAX_CUTS];
uniform int cut_count = 0;


// x: 1 dentro de alguma faixa cortada, 0 fora (borda macia de CUT_EDGE); as pontas do corte são
// retas (a lâmina larga não corta a grama atrás de quem a soltou). y: o mesmo nas faixas queimadas,
// de pontas redondas.
vec2 cut_share(vec2 point) {
	vec2 share = vec2(0.0);

	for (int index = 0; index < min(cut_count, MAX_CUTS); index++) {
		vec2 start = cut_lines[index].xy;
		vec2 line = cut_lines[index].zw - start;
		float reach = max(length(line), 0.001);
		vec2 heading = line / reach;
		float along = dot(point - start, heading);
		float across = abs(dot(point - start, vec2(-heading.y, heading.x)));
		float past_ends = max(-along, along - reach);
		float is_burn = step(cut_half_widths[index], 0.0);
		// Beira do queimado em ondas, não reta.
		float wave = 0.2 * sin(along * 0.8 + float(index)) + 0.1 * sin(along * 2.1 + 1.7);
		float half_width = abs(cut_half_widths[index]) * (1.0 + wave * is_burn);
		float capsule = length(vec2(max(past_ends, 0.0), across));
		float distance_out = mix(across, capsule, is_burn);
		float beside = smoothstep(half_width - CUT_EDGE, half_width, distance_out);
		float ends = mix(1.0 - smoothstep(0.0, CUT_EDGE, past_ends), 1.0, is_burn);
		float inside = (1.0 - beside) * ends;

		share = max(share, vec2(inside * (1.0 - is_burn), inside * is_burn));
	}

	return share;
}
