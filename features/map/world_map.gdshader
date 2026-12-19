shader_type canvas_item;
// O mapa do jogador: o desenho do andar (picture, art/map) onde ele já passou (explored) e papel em
// branco no resto, com a tinta mais escura na beira do que se conhece.

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D explored : filter_linear, repeat_disable;
// O pedaço do mapa na tela: o meio e o tamanho, de 0 a 1.
uniform vec2 center = vec2(0.5);
uniform vec2 extent = vec2(0.2);
uniform vec3 paper : source_color = vec3(0.80, 0.71, 0.54);
uniform vec3 ink : source_color = vec3(0.42, 0.31, 0.18);
uniform float ink_share = 0.45;

// Em inteiros: com seno, o mesmo canto saía diferente em casas vizinhas e o papel ficava em blocos.
float hash(vec2 cell) {
	uvec2 at = uvec2(ivec2(cell) + 4096);
	uint mixed = at.x * 1597334677u ^ at.y * 3812015801u;

	mixed = (mixed ^ (mixed >> 15u)) * 2246822519u;

	return float((mixed ^ (mixed >> 13u)) & 65535u) / 65535.0;
}

float grain(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = smoothstep(0.0, 1.0, fract(at));

	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), inside.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), inside.x),
		inside.y
	);
}

// Cinco tamanhos de mancha, cada um girado: num eixo só, de perto, via-se a grade das casas.
float stains(vec2 at) {
	const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float share = 0.5;

	at *= 40.0;

	for (int octave = 0; octave < 5; octave++) {
		at = TURN * at * 2.3;
		sum += grain(at) * share;
		share *= 0.6;
	}

	return sum / 1.153;
}

void fragment() {
	vec2 at = center + (UV - 0.5) * extent;
	float stain = stains(at);
	vec3 blank = paper * mix(0.86, 1.06, stain);
	bool is_outside = any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)));
	float seen = is_outside ? 0.0 : texture(explored, at).r;
	vec3 drawn = texture(picture, at).rgb;

	// A beira do conhecido treme como borda de tinta no papel.
	seen = smoothstep(0.25, 0.65, seen + (stain - 0.5) * 0.3 * step(0.001, seen));
	drawn = mix(drawn, drawn * paper * 1.5, 0.35);
	blank = mix(blank, ink, 4.0 * seen * (1.0 - seen) * ink_share);
	COLOR = vec4(mix(blank, drawn, seen), 1.0);
}
