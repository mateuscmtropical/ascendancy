shader_type spatial;

// A cera das velas dos salões (tools_src/build_dungeon_kit_hearth.py): perto do pavio a chama a atravessa e ela acende
// por dentro. A cor do vértice não é cor: vermelho é esse brilho, verde o sombreado e azul a semente da vela, a mesma da
// chama dela (candle_flame.gdshader), para as duas tremerem juntas. O pavio é cera quase preta.

uniform vec3 wax_color : source_color = vec3(0.84, 0.74, 0.56);
uniform vec3 glow_color : source_color = vec3(1.0, 0.60, 0.24);
uniform float glow_energy = 0.75;
// A luz da vela fica colada nela e lavava a cera de branco; cada luz vale no máximo isto.
uniform float most_light = 0.55;


void fragment() {
	float seed = COLOR.b;

	ALBEDO = wax_color * COLOR.g * COLOR.g;
	ROUGHNESS = 0.5;
	SPECULAR = 0.35;
	EMISSION = glow_color * COLOR.r * glow_energy * (0.9 + 0.1 * sin(TIME * (5.0 + 3.0 * seed) + seed * 40.0));
}


void light() {
	vec3 reaching = LIGHT_COLOR * ATTENUATION / PI;

	reaching *= min(most_light / max(max(reaching.r, reaching.g), max(reaching.b, 0.001)), 1.0);
	DIFFUSE_LIGHT += reaching * max(dot(NORMAL, LIGHT), 0.0);
}
