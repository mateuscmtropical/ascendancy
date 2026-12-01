shader_type canvas_item;
render_mode unshaded;
// Quadro de impacto da explosão cheia (ImpactFrame): um passe de tela cheia que não lê a cena, uma
// amostra de textura (as runas do círculo mágico). phase corre de 0 a 3: de 0 a 1 o quadro A, de 1
// a 2 o quadro B (creme chapado), de 2 a 3 o creme some revelando o mundo. O desenho de A fica
// centrado no ponto do impacto na tela (impact_center, em SCREEN_UV) e é medido em alturas de tela.
// Dois desenhos de A, os dois nossos (nada de linhas radiais, nada de mundo em negativo):
// - 0, selo partido: tela branco-quente; o selo de runas carmesim do alvo racha em seis lascas que
//   escorregam e giram, e anéis concêntricos partidos em arcos (carmesim e dourado alternados)
//   correm para fora como um chão de vidro estilhaçado em volta do golpe;
// - 1, eclipse: tela branco-quente com um sol negro carmesim no alvo, coroa dourada de bordas em
//   língua, as runas douradas dentro do disco e dois anéis finos carmesins abrindo em volta.
// plain (reduzir clarões) troca tudo por creme chapado na opacidade cover.

uniform sampler2D runes_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float phase : hint_range(0.0, 3.0) = 0.0;
uniform vec2 impact_center = vec2(0.5, 0.5);
uniform int design : hint_range(0, 1) = 0;
uniform float cover : hint_range(0.0, 1.0) = 1.0;
uniform bool plain = false;
uniform vec3 hot_white : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 crimson : source_color = vec3(0.227, 0.039, 0.078);
uniform vec3 ember_red : source_color = vec3(0.62, 0.07, 0.09);
uniform vec3 gold : source_color = vec3(0.95, 0.7, 0.26);
uniform vec3 pale_gold : source_color = vec3(1.0, 0.9, 0.62);
uniform vec3 cream : source_color = vec3(0.949, 0.902, 0.812);
// Selo partido: raio do selo (alturas de tela) no começo e no fim de A, anéis por oitava de
// distância, quanto eles correm para fora e quantas lascas o selo vira.
uniform float seal_radius_from = 0.15;
uniform float seal_radius_to = 0.2;
uniform float rings_per_octave = 2.2;
uniform float ring_run = 0.9;
uniform float seal_shards = 6.0;
// Eclipse: raio do disco no começo e no fim de A.
uniform float disc_radius_from = 0.11;
uniform float disc_radius_to = 0.15;
// O anel de runas fraco do quadro B, abrindo do primeiro ao segundo raio até o fim do sumiço.
uniform float faint_ring_from = 0.28;
uniform float faint_ring_to = 0.5;
uniform float faint_ring_strength : hint_range(0.0, 0.3) = 0.07;

const float TAU_TURNS = 6.28318530718;

float hash_of(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

// Máscara das runas (0 a 1) num anel de raio radius em volta do centro, girado turn radianos.
float runes_at(vec2 offset, float radius, float turn) {
	vec2 turned = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * offset;

	return texture(runes_mask, turned / (radius * 2.0) + 0.5).r;
}

// Linha fina de espessura width pixels em volta de onde value cruza o zero, sem serrilhado; pixel é
// quanto value anda por pixel, medido numa coordenada contínua (a derivada de um valor quebrado em
// lascas pularia nas emendas e riscaria a tela).
float thin_line(float value, float pixel, float width) {
	float pixels = abs(value) / max(pixel, 0.00001);

	return 1.0 - smoothstep(width - 0.75, width + 0.75, pixels);
}

vec3 shattered_seal(vec2 offset, float progress) {
	float distance_to_center = length(offset);
	float angle = atan(offset.y, offset.x);
	float seal = mix(seal_radius_from, seal_radius_to, progress);
	float sector = floor((angle / TAU_TURNS + 0.5) * seal_shards);
	float slip = hash_of(vec2(sector, 7.0)) - 0.5;
	float shard_radius = seal * (1.0 + slip * 0.12 * progress);
	float shard_turn = progress * 0.35 + slip * 0.5 * progress;
	float band = log2(max(distance_to_center, 0.001) / seal) * rings_per_octave - progress * ring_run;
	float ring_index = floor(band);
	float arcs = 4.0 + max(ring_index, 0.0) * 3.0;
	float arc = floor((angle / TAU_TURNS + hash_of(vec2(ring_index, 1.0))) * arcs);
	float shard = hash_of(vec2(ring_index, arc));
	float ring_width = mix(1.5, 7.0, smoothstep(seal, seal * 5.0, distance_to_center));
	float band_pixel = fwidth(band);
	float radius_pixel = fwidth(distance_to_center);
	float ring = thin_line(fract(band + (shard - 0.5) * 0.22 + 0.5) - 0.5, band_pixel, ring_width);
	float outside = step(seal * 1.18, distance_to_center);
	vec3 ring_color = mix(crimson, gold, mod(ring_index, 2.0));
	float rim = thin_line(distance_to_center - shard_radius, radius_pixel, 2.5);
	float runes = runes_at(offset, shard_radius * 0.98, shard_turn);
	float core_glow = exp(-distance_to_center / (seal * 0.35));
	vec3 color = mix(hot_white, pale_gold, core_glow * 0.25);

	ring *= outside * step(0.3, shard);
	color = mix(color, ring_color, ring);
	color = mix(color, ember_red, runes * (1.0 - outside));
	color = mix(color, crimson, rim);

	return color;
}

vec3 black_sun(vec2 offset, float progress) {
	float distance_to_center = length(offset);
	float angle = atan(offset.y, offset.x);
	float disc = mix(disc_radius_from, disc_radius_to, progress);
	float spikes = pow(abs(sin(angle * 6.0 + progress * 0.8)), 6.0);
	float tongues = pow(abs(sin(angle * 11.0 - 1.7 - progress * 1.3)), 3.0);
	float corona_edge = disc * (1.18 + 0.75 * spikes * (0.6 + 0.4 * progress) + 0.22 * tongues);
	float edge_width = fwidth(distance_to_center);
	float in_corona = 1.0 - smoothstep(corona_edge - edge_width, corona_edge + edge_width, distance_to_center);
	float in_disc = 1.0 - smoothstep(disc - edge_width, disc + edge_width, distance_to_center);
	float corona_heat = smoothstep(corona_edge, disc, distance_to_center);
	float halo_near = thin_line(distance_to_center - disc * (2.3 + progress * 0.6), edge_width, 2.0);
	float halo_far = thin_line(distance_to_center - disc * (3.4 + progress * 1.4), edge_width, 1.5);
	float runes = runes_at(offset, disc * 0.92, progress * -0.4);
	vec3 color = hot_white;

	color = mix(color, mix(gold, ember_red, step(0.62, corona_heat)), in_corona);
	color = mix(color, crimson, thin_line(distance_to_center - corona_edge, edge_width, 1.5) * in_corona);
	color = mix(color, crimson, max(halo_near, halo_far));
	color = mix(color, hot_white, thin_line(distance_to_center - disc * 1.04, edge_width, 1.5));
	color = mix(color, mix(crimson, gold, runes * 0.85), in_disc);

	return color;
}

// O anel de runas quase invisível sobre o creme de B, ainda abrindo.
vec3 faint_cream(vec2 offset, float progress) {
	float radius = mix(faint_ring_from, faint_ring_to, progress);
	float runes = runes_at(offset, radius, progress * 0.5);

	return mix(cream, ember_red, runes * faint_ring_strength);
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 offset = (SCREEN_UV - impact_center) * vec2(aspect, 1.0);
	float stage = floor(phase);
	float progress = fract(phase);
	vec3 color = cream;
	float alpha = 1.0;

	if (plain) {
		COLOR = vec4(cream, cover);
	} else if (stage < 1.0) {
		color = design == 0 ? shattered_seal(offset, progress) : black_sun(offset, progress);
		COLOR = vec4(color, cover);
	} else {
		// B e o sumiço: o anel fraco segue abrindo de B até o fim.
		color = faint_cream(offset, clamp((phase - 1.0) * 0.5, 0.0, 1.0));
		// O sumiço já começa mais claro: o primeiro quadro dele não repete o creme cheio de B.
		alpha = stage < 2.0 ? 1.0 : 1.0 - smoothstep(-0.4, 1.0, progress);
		COLOR = vec4(color, alpha * cover);
	}
}
