shader_type canvas_item;
render_mode blend_add;

// As brasas da espera de um lugar que ainda se ergue (features/ui/place_title.gd): sobem devagar no
// escuro, de um calor fraco embaixo, e apagam antes de chegar ao nome. O relógio é de quem as mostra
// (seconds): com o do motor, cada quadro demorado as faria saltar.

uniform float seconds = 0.0;
// Quanto disso se vê agora, de 0 a 1.
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ember : source_color = vec3(1.0, 0.5, 0.14);
uniform vec3 warmth : source_color = vec3(0.3, 0.075, 0.02);
// Cada camada: brasas por altura de tela, alturas de tela por segundo, tamanho e brilho.
const vec4 LAYERS[3] = {
	vec4(5.0, 0.085, 0.030, 1.0), vec4(8.0, 0.055, 0.034, 0.7), vec4(13.0, 0.034, 0.040, 0.4)
};
// Que parte das casas da grade tem uma brasa.
const float SHARE = 0.34;
// Até onde elas sobem, em partes da tela.
const float HIGHEST = 0.66;


vec3 chance(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));

	mixed += dot(mixed, mixed.yxz + 33.33);

	return fract((mixed.xxy + mixed.yzz) * mixed.zyx);
}


void fragment() {
	// x em alturas de tela, y de baixo para cima.
	vec2 point = vec2(UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0 - UV.y);
	float low = 1.0 - clamp(point.y / HIGHEST, 0.0, 1.0);
	float breath = 0.85 + 0.15 * sin(seconds * 1.1 + UV.x * 4.0);
	vec3 shown = warmth * pow(1.0 - point.y, 3.5) * breath;

	for (int layer = 0; layer < 3; layer++) {
		vec4 kind = LAYERS[layer];
		vec2 at = vec2(point.x + 0.02 * sin(seconds * 0.7 + point.y * 9.0 + float(layer) * 2.1),
				point.y - seconds * kind.y) * kind.x;
		vec3 fate = chance(floor(at) + float(layer) * 57.0);
		vec2 off = fract(at) - 0.5 - (fate.yz - 0.5) * 0.6;
		float size = kind.z * (0.6 + 0.8 * fate.y);
		float flicker = 0.7 + 0.3 * sin(seconds * (3.0 + 4.0 * fate.z) + fate.y * 40.0);
		float core = 1.0 - smoothstep(size * 0.25, size, length(off));
		float halo = 1.0 - smoothstep(0.0, size * 6.0, length(off));
		float burning = step(fate.x, SHARE) * low * sqrt(low) * flicker * kind.w;

		shown += (ember + vec3(0.0, 0.35, 0.3) * core) * (core + halo * halo * 0.16) * burning;
	}

	// Um grão menor que um degrau de cor: sem ele o calor de baixo sairia em listras.
	shown += (chance(floor(FRAGCOORD.xy)).x - 0.5) / 255.0;
	COLOR = vec4(max(shown, 0.0) * strength, 1.0);
}
