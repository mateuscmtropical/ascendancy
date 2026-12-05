// Fuligem de quem estava perto de uma explosão: mancha preta roída por ruído no espaço do objeto,
// mais fechada quanto maior o scorch da instância. Incluído pela camada por cima de qualquer
// material (soot_overlay.gdshader) e pelos materiais que já saem com a fuligem dentro (os *_sooty),
// que assim desenham a malha uma vez só.

uniform vec3 soot_color : source_color = vec3(0.035, 0.03, 0.03);
uniform float soot_blotch_scale = 2.6;
instance uniform float scorch : hint_range(0.0, 1.0) = 0.0;


float soot_hash(vec3 point) {
	return fract(sin(dot(point, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}


float soot_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 local = fract(point);
	vec3 smooth_local = local * local * (3.0 - 2.0 * local);
	float bottom = mix(
			mix(soot_hash(cell), soot_hash(cell + vec3(1, 0, 0)), smooth_local.x),
			mix(soot_hash(cell + vec3(0, 1, 0)), soot_hash(cell + vec3(1, 1, 0)), smooth_local.x),
			smooth_local.y);
	float top = mix(
			mix(soot_hash(cell + vec3(0, 0, 1)), soot_hash(cell + vec3(1, 0, 1)), smooth_local.x),
			mix(soot_hash(cell + vec3(0, 1, 1)), soot_hash(cell + vec3(1, 1, 1)), smooth_local.x),
			smooth_local.y);

	return mix(bottom, top, smooth_local.z);
}


// Quanto da cor de baixo a fuligem tapa no ponto object_position (do modelo, antes de vento ou queda).
float soot_cover(vec3 object_position) {
	float blotch = soot_noise(object_position * soot_blotch_scale) * 0.65
			+ soot_noise(object_position * soot_blotch_scale * 3.1) * 0.35;
	float cover = smoothstep(1.0 - scorch * 1.25, 1.15 - scorch * 0.9, blotch + scorch * 0.35);

	return cover * min(scorch * 1.6, 0.85);
}
