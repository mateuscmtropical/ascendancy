// A cor de cada árvore de folha larga: em algumas manchas do mundo os bosques são de outono, amarelos e
// laranja; em outras, puxam ao turquesa; no resto ficam verdes. Cada árvore com o tom dela, na mesma
// conta de perto (foliage_canopy) e de longe (tree_impostor), pelo pé da árvore.

const vec3 AUTUMN_GOLD = vec3(1.7, 1.02, 0.07);
const vec3 AUTUMN_ORANGE = vec3(1.9, 0.68, 0.05);
const vec3 TEAL_LEAVES = vec3(0.16, 0.98, 0.62);


float autumn_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}


// De 0 a 1, em manchas com size metros de lado.
float grove_noise(vec2 root, float size) {
	vec2 at = root / size;
	vec2 cell = floor(at);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(at));

	return mix(
		mix(autumn_hash(cell), autumn_hash(cell + vec2(1.0, 0.0)), blend.x),
		mix(autumn_hash(cell + vec2(0.0, 1.0)), autumn_hash(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}


// Árvore mais esticada que isto é de beira de lagoa (WildsPondTrees), sempre de outono.
const float POND_TREE_STRETCH = 1.22;


// rgb = a cor da árvore, a = quanto dela entra (0: o verde da folha). stretch: altura sobre largura.
vec4 autumn_of(vec2 root, float stretch) {
	float draw = autumn_hash(floor(root * 3.0) + 0.5);
	vec3 color = mix(AUTUMN_GOLD, AUTUMN_ORANGE, smoothstep(0.45, 0.75, draw));

	if (stretch > POND_TREE_STRETCH) {
		// WildsPondTrees.STRETCH (1.25 a 1.57) tem uma altura de grupo coerente.
		// A margem ganha massas douradas altas e cobres mais baixos entre elas. Mantemos
		// a variação individual, e a mesma conta/proporção vale também no atlas distante.
		float mass = smoothstep(1.25, 1.57, stretch);
		float copper = mix(1.0 - mass, draw, 0.22);
		return vec4(mix(AUTUMN_GOLD, AUTUMN_ORANGE, smoothstep(0.2, 0.8, copper)), 1.0);
	}

	if (grove_noise(root, 170.0) > 0.74 && draw > 0.12) {
		return vec4(color, 1.0);
	}

	return vec4(TEAL_LEAVES, smoothstep(0.3, 0.62, grove_noise(root + 5000.0, 260.0) + (draw - 0.5) * 0.5) * 0.8);
}


vec3 autumn_leaves(vec3 leaves, vec4 autumn) {
	return mix(leaves, autumn.rgb * dot(leaves, vec3(0.45, 1.0, 0.45)), autumn.a);
}
