shader_type spatial;
render_mode world_vertex_coords;

// Vidro das janelas da cidade: escuro e brilhante de dia; ao anoitecer parte das janelas acende
// com luz quente fraca de vela (idade média). night_glow vem de features/sky/day_night_cycle.gd.
// Atrás do vidro há um quarto de mentira: a linha do olho segue para dentro de uma caixa do tamanho
// da janela e pinta o que encontra (cortina, gente, lampião, estante, parede), então ele anda com a
// câmera e não custa malha nenhuma. UV2 (tools_src/frame_window_panes.py) diz onde a vidraça começa
// e acaba e qual é o sorteio dela; a beira da vidraça e o lado de dentro, sem UV2,
// mal acendem (bare_glow). Longe, onde o quarto ficaria menor que um pixel, sobra a cor média dele.

global uniform float night_glow;

uniform vec3 glass_color : source_color = vec3(0.227, 0.306, 0.4);
uniform vec3 candle_color : source_color = vec3(1.0, 0.72, 0.38);
uniform float candle_energy : hint_range(0.0, 4.0) = 1.4;
uniform float lit_share : hint_range(0.0, 1.0) = 0.62;
uniform float pane_cell = 1.4;
// Quanto acende o vidro sem quarto: tudo na lanterna; na janela ele é só a beira da vidraça.
uniform float bare_glow : hint_range(0.0, 1.0) = 1.0;
// De dia o quarto é uma sombra atrás do reflexo; de noite, com a vela apagada, menos ainda.
uniform float day_room_energy : hint_range(0.0, 1.0) = 0.1;
uniform float dark_room_energy : hint_range(0.0, 1.0) = 0.03;
// Metros por pixel em que o quarto começa a se desfazer na cor média e em que já é só ela.
uniform vec2 room_fade = vec2(0.035, 0.11);

// Beira da vidraça na fração de UV2 (frame_window_panes.EDGE).
const float EDGE = 0.1;
const float ROOM_SIDE = 0.75;
const float SILL_HEIGHT = 0.9;
const float CURTAIN_DEPTH = 0.1;
const vec3 WOOD = vec3(0.2, 0.095, 0.045);
const vec3 AVERAGE_ROOM = vec3(0.42, 0.29, 0.17);

varying vec3 world_position;
varying vec3 world_normal;
varying flat float house_draw;


float pane_hash(vec3 cell) {
	return fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}


void vertex() {
	world_position = VERTEX;
	world_normal = NORMAL;
	house_draw = pane_hash(floor(MODEL_MATRIX[3].xyz * 0.5));
}


vec3 wall_paint(float draw) {
	return draw < 0.25 ? vec3(0.62, 0.4, 0.17) : (draw < 0.5 ? vec3(0.5, 0.2, 0.13)
			: (draw < 0.75 ? vec3(0.27, 0.36, 0.24) : vec3(0.6, 0.47, 0.34)));
}


vec3 cloth_paint(float draw) {
	return draw < 0.3 ? vec3(0.55, 0.12, 0.09) : (draw < 0.6 ? vec3(0.62, 0.5, 0.33)
			: (draw < 0.8 ? vec3(0.13, 0.25, 0.36) : vec3(0.26, 0.33, 0.13)));
}


// 1 dentro da forma (inside > 0, em metros), com a beira de um pixel.
float shape(float inside, float pixel) {
	return clamp(inside / max(pixel, 0.004) + 0.5, 0.0, 1.0);
}


// Parede do fundo. at: metros a partir do meio da janela; up: metros acima do piso.
vec3 back_wall(vec2 at, float up, vec3 paint, float draw, float pixel) {
	vec3 color = mix(WOOD * 1.3, paint, shape(up - 0.95, pixel));

	color = mix(color, WOOD * 0.8, shape(0.035 - abs(up - 0.97), pixel));

	if (draw < 0.5) {
		// Estante: prateleiras de madeira com lombadas e potes de alturas e cores sorteadas.
		float shelf = (up - 1.0) / 0.42;
		float row = floor(shelf);
		float above = fract(shelf) * 0.42;
		float column = floor(at.x / 0.085);
		float spine = pane_hash(vec3(column, row, draw * 91.0));
		float inside = min(0.62 - abs(at.x + (draw - 0.25) * 1.2), min(up - 1.0, 2.68 - up));
		float book = shape(min(0.2 + 0.16 * spine - above, 0.036 - abs(fract(at.x / 0.085) - 0.5) * 0.085), pixel);
		vec3 stock = mix(WOOD * 0.45, cloth_paint(fract(spine * 7.3)) * 1.25, book * step(0.16, spine));

		stock = mix(stock, WOOD * 1.7, shape(0.02 - above, pixel));
		color = mix(color, stock, shape(inside, pixel));
	} else if (draw < 0.8) {
		// Quadro: moldura dourada, morro e céu.
		vec2 from = abs(at - vec2((draw - 0.65) * 1.6, 0.1));
		float inside = min(0.36 - from.x, 0.27 - from.y);
		float hill = 0.04 * sin(at.x * 9.0 + draw * 40.0) - at.y + 0.08;
		vec3 canvas = mix(vec3(0.4, 0.52, 0.55), vec3(0.17, 0.28, 0.12), shape(hill, pixel));

		color = mix(color, mix(vec3(0.62, 0.38, 0.1), canvas, shape(inside - 0.045, pixel)), shape(inside, pixel));
	}

	return color;
}


// O quarto visto de at (metros do meio da vidraça de tamanho size) na direção ray (x direita,
// y cima, z para dentro). glow: a vela acesa, 0 a 1. Devolve a luz que sai dele.
vec3 room(vec2 at, vec2 size, vec3 ray, float draw, float glow, float dimness, float pixel) {
	float second = fract(draw * 17.31);
	float third = fract(draw * 53.77);
	float fourth = fract(draw * 131.9);
	vec2 half_size = size * 0.5;
	float wide = half_size.x + ROOM_SIDE;
	float floor_y = -half_size.y - (size.y > 2.0 ? 0.0 : SILL_HEIGHT);
	float ceiling_y = half_size.y + 0.5;
	float deep = mix(2.3, 3.4, second);
	vec3 from = vec3(at, 0.0);
	vec3 paint = wall_paint(third);
	float to_back = deep / ray.z;
	float to_side = (sign(ray.x) * wide - at.x) / (abs(ray.x) > 1e-4 ? ray.x : 1e-4);
	float to_level = ((ray.y > 0.0 ? ceiling_y : floor_y) - at.y) / (abs(ray.y) > 1e-4 ? ray.y : 1e-4);
	float reach = min(to_back, min(to_side, to_level));
	vec3 hit = from + ray * reach;
	vec3 facing;
	vec3 color;

	if (reach == to_back) {
		color = back_wall(hit.xy, hit.y - floor_y, paint, fourth, pixel * 1.5);
		facing = vec3(0.0, 0.0, -1.0);
	} else if (reach == to_side) {
		color = mix(WOOD * 1.3, paint * 0.9, shape(hit.y - floor_y - 0.95, pixel * 1.5));
		facing = vec3(-sign(ray.x), 0.0, 0.0);
	} else if (ray.y > 0.0) {
		// Forro de tábuas claras com vigas escuras.
		color = mix(vec3(0.42, 0.27, 0.15), WOOD, shape(0.09 - abs(fract(hit.z / 0.8) - 0.5) * 0.8, pixel * 1.5));
		facing = vec3(0.0, -1.0, 0.0);
	} else {
		color = WOOD * (1.5 + 0.5 * step(0.5, fract(hit.x / 0.36)));
		color = mix(color, cloth_paint(second), shape(min(0.7 - abs(hit.x), 0.8 - abs(hit.z - deep * 0.5)), pixel * 1.5));
		facing = vec3(0.0, 1.0, 0.0);
	}

	// O lampião no meio do quarto, a sombra macia dos cantos e o que resta de luz sem ele.
	vec3 lamp = vec3((second - 0.5) * size.x * 0.7, ceiling_y - 0.5, deep * 0.55);
	vec3 toward_lamp = lamp - hit;
	float away = dot(toward_lamp, toward_lamp);
	float lit = (0.35 + 0.65 * clamp(dot(facing, toward_lamp) * inversesqrt(away), 0.0, 1.0)) / (0.5 + 0.55 * away);
	vec3 to_corner = vec3(wide - abs(hit.x), min(hit.y - floor_y, ceiling_y - hit.y), deep - hit.z);
	float middle = to_corner.x + to_corner.y + to_corner.z - max(to_corner.x, max(to_corner.y, to_corner.z));
	vec3 warm = candle_color * candle_energy * glow;
	vec3 light = warm * lit * 3.5 + vec3(0.75, 0.88, 1.0) * dimness;

	color *= light * mix(0.5, 1.0, smoothstep(0.0, 0.55, middle));

	// Alguém em casa: de pé perto do lampião, um lado na luz.
	if (third > 0.64 && glow > 0.01) {
		vec3 there = from + ray * (deep * 0.42 / ray.z);
		vec2 body = there.xy - vec2((fourth - 0.5) * size.x * 0.8 + 0.03 * sin(TIME * 0.4 + draw * 30.0), floor_y);
		float head = 0.115 - length((body - vec2(0.0, 1.6)) * vec2(1.12, 0.9));
		float trunk = 0.21 - 0.05 * smoothstep(1.1, 0.8, body.y) - abs(body.x) - max(body.y - 1.3, 0.0) * 0.75;
		float figure = max(shape(head, pixel), shape(min(trunk, 1.47 - body.y), pixel));
		vec3 clothes = head > 0.0 ? vec3(0.4, 0.22, 0.13) : cloth_paint(fourth) * 0.7;

		color = mix(color, clothes * warm * (0.3 + 0.7 * smoothstep(-0.12, 0.16, body.x * sign(lamp.x - body.x))), figure);
	}

	// O lampião: chama, halo curto e a corrente que o segura.
	vec2 beside = (from + ray * (lamp.z / ray.z)).xy - lamp.xy;
	float chain = shape(0.008 - abs(beside.x), pixel) * step(0.0, beside.y);
	float halo = exp(-dot(beside, beside) * 42.0);

	color = mix(color, WOOD * 0.4 * (warm + dimness), chain * 0.8);
	color = mix(color, WOOD * (warm * 0.5 + dimness), shape(0.09 - length(beside), pixel) * (1.0 - glow));
	color += warm * (halo * 0.55 + 1.3 * shape(0.065 - length(beside * vec2(1.25, 0.8)), pixel));

	// Cortina rente ao vidro: duas abas franzidas, mais estreitas onde o laço as prende; umas poucas
	// janelas a têm fechada, com a luz do quarto atravessando o pano.
	vec2 cloth_at = at + ray.xy * (CURTAIN_DEPTH / ray.z);
	float drop = (cloth_at.y + half_size.y) / size.y;
	float open_share = mix(0.1, 0.24, fourth) * mix(0.55, 1.15, smoothstep(0.0, 0.62, abs(drop - 0.38)));
	float is_closed = step(0.93, second);
	float inside = max(size.x * open_share - (half_size.x - abs(cloth_at.x)), is_closed);
	float pleat = 0.5 + 0.5 * sin(cloth_at.x * 46.0 + 1.4 * sin(cloth_at.y * 2.3 + draw * 20.0));
	vec3 cloth = cloth_paint(fract(draw * 71.3)) * mix(0.55, 1.1, pleat);

	cloth *= warm * mix(0.42, 1.15, is_closed) * (0.65 + 0.35 * drop) + vec3(0.8, 0.9, 1.0) * dimness * 0.8;

	return mix(color, cloth, shape(inside, pixel));
}


void fragment() {
	// A compressão da malha devolve o zero do vidro sem quarto como um quase zero, até negativo.
	bool has_room = UV2.x > EDGE * 0.5;
	vec3 cell = has_room ? vec3(floor(UV2), house_draw * 64.0) : floor(world_position / pane_cell);
	float chance = pane_hash(cell);
	float is_lit = step(chance, lit_share);
	float flicker = 0.85 + 0.15 * sin(TIME * (1.3 + 2.0 * chance) + chance * 30.0);
	float burning = night_glow * is_lit * mix(0.6, 1.0, chance / max(lit_share, 0.001)) * flicker;

	ALBEDO = glass_color;
	ROUGHNESS = 0.12;
	METALLIC = 0.4;
	EMISSION = candle_color * candle_energy * burning * bare_glow;

	if (has_room) {
		vec3 outward = normalize(world_normal);
		vec3 right = normalize(vec3(outward.z, 0.0, -outward.x));
		vec3 sight = normalize(world_position - CAMERA_POSITION_WORLD);
		vec3 ray = vec3(dot(sight, right), sight.y, max(-dot(sight, outward), 0.04));
		vec2 share = (fract(UV2) - EDGE) / (1.0 - 2.0 * EDGE);
		// O tamanho da vidraça: quantos metros o ponto anda para quanto da fração.
		vec2 step_right = vec2(dot(dFdx(world_position), right), dot(dFdy(world_position), right));
		vec2 step_up = vec2(dFdx(world_position).y, dFdy(world_position).y);
		vec2 share_right = vec2(dFdx(share.x), dFdy(share.x));
		vec2 share_up = vec2(dFdx(share.y), dFdy(share.y));
		vec2 size = clamp(
				vec2(
					dot(step_right, share_right) / max(dot(share_right, share_right), 1e-10),
					dot(step_up, share_up) / max(dot(share_up, share_up), 1e-10)),
				vec2(0.2), vec2(6.0));
		float pixel = max(length(dFdx(world_position)), length(dFdy(world_position)));
		float dimness = mix(day_room_energy, dark_room_energy, night_glow);
		vec3 average = AVERAGE_ROOM * (candle_color * candle_energy * burning * 2.9 + dimness);
		float far_share = smoothstep(room_fade.x, room_fade.y, pixel);

		EMISSION = average;

		if (far_share < 1.0) {
			vec3 seen = room((share - 0.5) * size, size, ray, pane_hash(cell + 3.7), burning, dimness, pixel);

			EMISSION = mix(seen, average, far_share);
		}

		// O reflexo do céu cobre o quarto conforme se olha de lado.
		EMISSION *= 0.35 + 0.65 * smoothstep(0.04, 0.45, ray.z);
	}
}
