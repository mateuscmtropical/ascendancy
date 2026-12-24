// Bosques de outono: em algumas manchas do mundo as árvores de folha larga são amarelas e laranja, cada
// uma de um tom. A mesma conta de perto (foliage_canopy) e de longe (tree_impostor), pelo pé da árvore.

const vec3 AUTUMN_GOLD = vec3(1.7, 1.02, 0.07);
const vec3 AUTUMN_ORANGE = vec3(1.9, 0.68, 0.05);


float autumn_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}


// rgb = cor de outono da árvore, a = 1 se ela é de outono.
vec4 autumn_of(vec2 root) {
	vec2 at = root / 170.0;
	vec2 cell = floor(at);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	float grove = mix(
		mix(autumn_hash(cell), autumn_hash(cell + vec2(1.0, 0.0)), blend.x),
		mix(autumn_hash(cell + vec2(0.0, 1.0)), autumn_hash(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
	float draw = autumn_hash(floor(root * 3.0) + 0.5);
	vec3 color = mix(AUTUMN_GOLD, AUTUMN_ORANGE, smoothstep(0.45, 0.75, draw));

	return vec4(color, step(0.74, grove) * step(0.12, draw));
}


vec3 autumn_leaves(vec3 leaves, vec4 autumn) {
	return mix(leaves, autumn.rgb * dot(leaves, vec3(0.45, 1.0, 0.45)), autumn.a);
}
