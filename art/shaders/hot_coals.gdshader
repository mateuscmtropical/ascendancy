shader_type spatial;

// A brasa dos braseiros, das tochas e da fogueira dos salões (tools_src/build_dungeon_kit_hearth.py). A cor do vértice
// não é cor: vermelho é o quanto aquele ponto está quente (fundo no monte), verde a cinza em cima dele e azul a semente
// do pedaço. O carvão é preto; o calor aparece nas fendas e no que fica por baixo, e respira devagar, cada pedaço no
// tempo dele. O dono (31/12): "3D ruim de dentro da dungeon, tipo esqueletos e lava": a brasa antiga era laranja lisa.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 char_color : source_color = vec3(0.13, 0.115, 0.11);
uniform vec3 ash_color : source_color = vec3(0.48, 0.45, 0.43);
uniform vec3 dull_color : source_color = vec3(0.70, 0.06, 0.01);
uniform vec3 hot_color : source_color = vec3(1.0, 0.42, 0.06);
uniform float energy = 1.9;
// Repetições do ruído por metro: as fendas largas e as finas.
uniform vec2 crack_size = vec2(2.6, 6.5);
// A luz do próprio fogo fica a meio metro daqui e estourava o carvão; cada luz vale no máximo isto.
uniform float most_light = 1.1;

varying vec3 spot;
varying vec3 side;


void vertex() {
	spot = VERTEX;
	side = abs(NORMAL);
}


float crack(float height, float wide) {
	return 1.0 - smoothstep(0.0, wide, abs(height - 0.47));
}


void fragment() {
	float heat = COLOR.r;
	float ash = COLOR.g;
	float seed = COLOR.b;
	vec2 flat_spot = side.x > side.z ? spot.zy : spot.xy;

	flat_spot = side.y > max(side.x, side.z) ? spot.xz : flat_spot;

	float coarse = texture(noise_texture, flat_spot * crack_size.x + vec2(7.1, 3.3) * seed).r;
	float fine = texture(noise_texture, flat_spot * crack_size.y + vec2(2.9, 5.7) * seed).r;
	float open = max(crack(coarse, 0.055), crack(fine, 0.06) * 0.6);
	float glow = heat * 0.85 + open * (0.1 + 0.8 * heat) - 0.3 * ash;

	glow *= 0.84 + 0.16 * sin(TIME * (0.9 + seed) + seed * 40.0 + coarse * 5.0);
	ALBEDO = mix(char_color, ash_color, min(ash * (0.35 + 0.9 * fine), 1.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	EMISSION = mix(dull_color, hot_color, smoothstep(0.45, 1.05, glow)) * smoothstep(0.08, 0.7, glow) * (0.35 + glow) * energy;
}


void light() {
	vec3 reaching = LIGHT_COLOR * ATTENUATION / PI;

	reaching *= min(most_light / max(max(reaching.r, reaching.g), max(reaching.b, 0.001)), 1.0);
	DIFFUSE_LIGHT += reaching * max(dot(NORMAL, LIGHT), 0.0);
}
