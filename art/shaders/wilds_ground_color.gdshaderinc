// Cor do chão do mundo gerado, pintada: relva na cor do bioma (cor do vértice) quebrada por manchas
// largas em pinceladas (verde-amarelado, verde fundo e tons quentes de sol), mosqueado médio,
// sugestão direcional de folhas de grama que entra onde o WildsGrass some (45 a 65 m), clareiras de
// terra, areia na margem e rocha nas ladeiras íngremes. De perto, o capim, a terra, as pedrinhas e as
// lajes saem da textura pintada ground_detail (tools_src/make_ground_detail_texture.py). As estradas
// vêm da grade road_map (WildsRoadMap): lajes na boca da vila, depois terra batida com dois sulcos de
// roda, pedrinhas soltas, a beira pisada e um fio de capim no meio. Usada pelo chão
// dos pedaços (wilds_ground.gdshader) e pelo chão de cratera que toma o lugar dele
// (wilds_scar.gdshader), para os dois casarem na emenda.

#include "res://art/shaders/distant_haze.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
global uniform sampler2D ground_detail : repeat_enable, filter_linear_mipmap_anisotropic;
// r = metros até a borda da pista (negativo dentro), g = metros do meio para o lado, b = metros desde
// a boca da estrada; um texel por metro a partir do canto road_rect.xy, road_rect.zw texels.
global uniform sampler2D road_map : repeat_disable, filter_linear;
global uniform vec4 road_rect;
// As ruas do lugar do plano (cidade, vila) mais perto, na mesma grade; b = 0 na rua de pedra e
// depois das lajes na ruela de terra (WildsPlaceStreets). a = 1 marca que o ponto é de lugar.
global uniform sampler2D place_map : repeat_disable, filter_linear;
global uniform vec4 place_rect;
// As estradas entre os lugares do andar (WildsTrails): uma casa a cada trail_rect.z metros a partir do
// canto trail_rect.xy, trail_rect.w casas de lado. r = lado, g = borda, b = meia largura, nas escalas
// de WildsTrails (SIDE_STEP, EDGE_STEP, HALF_STEP).
global uniform sampler2D trail_map : repeat_disable, filter_linear;
global uniform vec4 trail_rect;
global uniform sampler2D place_paving : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// Pedra da rua: repetições por metro, largura do meio-fio (m) e a cor dele.
uniform float place_paving_scale = 0.3;
uniform float place_curb_width = 0.26;
uniform vec3 place_curb_color : source_color = vec3(0.66, 0.62, 0.55);
uniform vec3 place_moss_color : source_color = vec3(0.4, 0.5, 0.24);
// Textura pintada do chão: repetições por metro, média do capim nela e quanto ela pesa.
uniform float detail_scale = 0.27;
uniform float turf_mean = 0.54;
uniform float turf_strength = 0.85;
uniform vec3 road_shadow_color : source_color = vec3(0.45, 0.33, 0.21);
uniform vec3 road_light_color : source_color = vec3(0.8, 0.65, 0.44);
uniform vec3 paving_color : source_color = vec3(0.83, 0.77, 0.66);
uniform vec3 pebble_color : source_color = vec3(0.86, 0.82, 0.74);
// Lajes da boca da vila até paving_until metros, desmanchando na terra.
uniform float paving_until = 13.0;
// A quantos metros da pista a estrada ainda muda o chão.
const float ROAD_REACH = 3.0;
// Meia distância entre os sulcos das rodas e onde começa o fio de capim entre eles (m).
uniform float rut_offset = 0.85;
uniform float strip_from = 40.0;
// Paredão talhado: rocha na sombra (fria) e no sol (quente), o topo claro, e quanto as faces entortam
// a luz.
uniform vec3 cliff_dark_color : source_color = vec3(0.4, 0.38, 0.44);
uniform vec3 cliff_light_color : source_color = vec3(0.71, 0.65, 0.58);
uniform vec3 cliff_top_color : source_color = vec3(0.9, 0.85, 0.75);
uniform float cliff_relief = 1.0;
uniform vec3 bare_soil_color : source_color = vec3(0.44, 0.37, 0.24);
// Paleta da grama (igual a art/shaders/grass_blades.gdshader) para a emenda além de 50 m.
uniform vec3 grass_root_color : source_color = vec3(0.24, 0.44, 0.09);
uniform vec3 grass_tip_color : source_color = vec3(0.5, 0.76, 0.17);
uniform vec3 grass_sun_tip_color : source_color = vec3(0.82, 0.92, 0.28);
// Relva de referência do campo (WildsChunkBuilder.MEADOW_GRASS), para escalar a paleta por bioma.
uniform vec3 meadow_reference_color : source_color = vec3(0.36, 0.66, 0.2);
// Puxa a relva do bioma do verde-esmeralda para o verde de sol; a mesma em grass_blades.gdshader.
const vec3 SUNNY_GRASS = vec3(1.28, 1.0, 0.72);
// Manchas largas de cor sobre a relva: verde-amarelado, verde fundo e capim quente de sol.
uniform vec3 patch_yellow_green_tint = vec3(1.26, 1.16, 0.64);
uniform vec3 patch_deep_green_tint = vec3(0.66, 0.82, 0.68);
uniform vec3 patch_sun_dried_tint = vec3(1.3, 1.06, 0.64);
// Direção das pinceladas de grama distante (mesmo rumo do vento em grass_blades.gdshader).
uniform vec2 grass_streak_direction = vec2(0.8, 0.6);
// Faixa em metros onde a sugestão de grama distante entra para cobrir o sumiço do WildsGrass.
uniform float far_grass_from = 44.0;
uniform float far_grass_to = 66.0;
uniform float far_grass_strength : hint_range(0.0, 1.0) = 0.65;
// Faixa em metros do microdetalhe próximo (grãos de terra, pontinhos e micro-relevo).
uniform float near_detail_from = 10.0;
uniform float near_detail_to = 18.0;
uniform float near_detail_strength : hint_range(0.0, 1.0) = 0.85;
// y da normal: acima de rock_slope_start é relva, abaixo de rock_slope_full é rocha.
uniform float rock_slope_start = 0.76;
uniform float rock_slope_full = 0.67;
uniform float bare_patch_share : hint_range(0.0, 1.0) = 0.55;
// Serras vistas de longe (a partir de mountain_detail_from m, cheio em mountain_detail_to):
// paredões de rocha riscados por ravinas que descem a encosta (projeção nos dois planos em pé,
// sem curva de nível: os estratos antigos viravam mármore), borda nítida entre rocha e relva,
// relva mais fria e escura no alto, manchas de mata nas encostas mansas e o alto dos picos claro.
// Perto o chão fica como está (o capim e as plantas de verdade cobrem).
// Referências e fontes: docs/research/distant_mountains.md.
uniform float mountain_detail_from = 140.0;
uniform float mountain_detail_to = 280.0;
uniform vec3 canopy_color : source_color = vec3(0.13, 0.3, 0.16);
uniform vec3 peak_color : source_color = vec3(0.94, 0.95, 0.98);
// Relva do alto das serras: multiplicador de cor e alturas (m) em que começa e fica cheio.
uniform vec3 alpine_tint = vec3(0.78, 0.88, 0.86);
uniform float alpine_from = 70.0;
uniform float alpine_to = 170.0;
// Altura (m) em que o alto dos picos começa a clarear e fica cheio.
uniform float peak_height_from = 150.0;
uniform float peak_height_full = 190.0;
// Ravinas: repetições por metro na horizontal e na vertical (alongadas encosta abaixo).
uniform float ravine_across = 0.018;
uniform float ravine_along = 0.005;
// Fundura (m) das ravinas pintadas para a luz (relevo que a malha grossa do horizonte não tem).
uniform float mountain_relief_strength = 14.0;
// Faixa (m) em que o detalhe das serras desbota para silhueta na névoa.
uniform float mountain_silhouette_from = 1300.0;
uniform float mountain_silhouette_full = 3200.0;


vec2 rotate_plane(vec2 point, float angle) {
	float cosine = cos(angle);
	float sine = sin(angle);

	return vec2(point.x * cosine - point.y * sine, point.x * sine + point.y * cosine);
}


// Variação pictórica de baixa e média frequência sobre a relva (multiplicador sobre o bioma).
vec3 painterly_variation(float macro_primary, float macro_secondary, float mid_mottle, float fine) {
	float yellow_patch = smoothstep(0.44, 0.78, macro_primary * 0.75 + mid_mottle * 0.25);
	float deep_patch = smoothstep(0.46, 0.8, (1.0 - macro_primary) * 0.65 + macro_secondary * 0.35);
	float warm_patch = smoothstep(0.58, 0.86, macro_secondary * 0.7 + mid_mottle * 0.3);
	vec3 tint = mix(vec3(1.0), patch_yellow_green_tint, yellow_patch * 0.55);

	tint = mix(tint, tint * patch_deep_green_tint, deep_patch * 0.5);
	tint = mix(tint, tint * patch_sun_dried_tint, warm_patch * 0.42);

	return tint * mix(0.88, 1.14, mid_mottle) * mix(0.93, 1.07, fine);
}


// 1 onde o chão é de lavoura madura (WestfoldSite.CROP_COLORS): nenhum bioma é tão mais vermelho que
// a relva do campo, e a paleta verde dela não vale ali.
float crop_share(vec3 biome_color) {
	return smoothstep(2.4, 3.0, biome_color.r / max(meadow_reference_color.r, 0.01));
}


// Sugestão de folhas de grama ao longe na mesma paleta do grass_blades.gdshader, escalada ao bioma.
vec3 far_grass_color(
	vec3 biome_color,
	vec3 variation,
	float streak,
	float fine,
	float macro_primary,
	float detail_share
) {
	vec3 biome_tint = clamp(biome_color / max(meadow_reference_color, vec3(0.01)), vec3(0.25), vec3(2.2));
	float pattern = mix(streak, fine, 0.35);
	float blade_height = clamp(mix(0.55, pattern, detail_share), 0.0, 1.0);
	float sun_glint = smoothstep(0.54, 0.88, streak * 0.7 + macro_primary * 0.3);
	vec3 tip_mix = mix(grass_tip_color, grass_sun_tip_color, sun_glint * (0.28 + 0.32 * detail_share));
	vec3 canopy = mix(grass_root_color, tip_mix, smoothstep(0.18, 0.86, blade_height));
	vec3 soft_variation = mix(vec3(1.0), variation, 0.5);

	return mix(canopy * biome_tint, biome_color * (0.72 + 0.5 * blade_height), crop_share(biome_color))
			* soft_variation;
}


// Microdetalhe de perto (~15 m): grãos de solo entre tufos, pontinhos claros/escuros e leve
// sombreamento direcional de micro-relevo; some com a distância para manter o fundo limpo.
vec3 apply_near_detail(vec3 base_color, vec2 world_xz, float camera_distance, float grass_mask) {
	float near_fade = (1.0 - smoothstep(near_detail_from, near_detail_to, camera_distance)) * near_detail_strength;

	// Longe o detalhe vale zero: sem as três leituras de textura (o chão de longe é meia tela).
	if (near_fade <= 0.0) {
		return base_color;
	}

	float micro_a = texture(detail_noise, world_xz * 1.15).r;
	float micro_b = texture(detail_noise, rotate_plane(world_xz, 1.1) * 2.65 + vec2(0.41, 0.73)).r;
	float micro_slope = texture(detail_noise, world_xz * 1.15 + vec2(0.06, 0.04)).r - micro_a;
	float soil_speck = smoothstep(0.62, 0.84, micro_a * 0.6 + micro_b * 0.4) * near_fade * grass_mask;
	float fleck = mix(1.0, mix(0.84, 1.16, smoothstep(0.2, 0.8, micro_b)), near_fade * 0.72);
	float relief = clamp(1.0 + micro_slope * 0.85 * near_fade, 0.85, 1.15);
	vec3 detailed = mix(base_color, bare_soil_color * 0.72, soil_speck * 0.42);

	return detailed * fleck * relief;
}


// t (0 a 1) em bands faixas chapadas com a borda macia de um pincel (o cel do resto do jogo).
float cel_bands(float t, float bands) {
	float scaled = clamp(t, 0.0, 0.999) * bands;
	float band = floor(scaled);
	float edge = smoothstep(0.85, 1.0, fract(scaled));

	return (band + edge) / (bands - 1.0) * 0.999;
}


// Quanto do detalhe das serras vale a camera_distance metros.
// Bem longe a rocha desbota na névoa (as serras do fundo viram silhueta azulada, sem ruído).
float mountain_detail_share(float camera_distance) {
	float near_share = smoothstep(mountain_detail_from, mountain_detail_to, camera_distance);
	float far_fade = smoothstep(mountain_silhouette_from, mountain_silhouette_full, camera_distance);

	return near_share * (1.0 - far_fade * 0.7);
}


// Rocha recortada das serras: ruído largo que decide onde a ladeira vira paredão.
float mountain_crag(vec2 world_xz) {
	return texture(detail_noise, world_xz * 0.009 + vec2(0.3, 0.7)).r;
}


// Ravinas da rocha (0 fundo, 1 crista), em riscos que descem a encosta: o ruído é lido nos dois
// planos em pé (z-y e x-y) pesados pela normal, então o risco não torce com o rumo da ladeira.
// step > 0: devolve também quanto cada plano sobe step metros adiante (em x e em z), para a luz.
vec3 mountain_ravines(vec3 point, vec3 up, float step) {
	vec2 scale = vec2(ravine_across, ravine_along);
	vec2 weight = pow(abs(up.xz), vec2(4.0));
	float share_x = weight.x / max(weight.x + weight.y, 0.0001);
	float facing_x = texture(detail_noise, point.zy * scale + vec2(0.61, 0.17)).r;
	float facing_z = texture(detail_noise, point.xy * scale + vec2(0.23, 0.48)).r;
	vec2 rise = vec2(0.0);
	vec2 ahead = vec2(step, 0.0);

	if (step > 0.0) {
		float ahead_x = texture(detail_noise, (point.xy + ahead) * scale + vec2(0.23, 0.48)).r;
		float ahead_z = texture(detail_noise, (point.zy + ahead) * scale + vec2(0.61, 0.17)).r;

		rise = vec2((ahead_x - facing_z) * (1.0 - share_x), (ahead_z - facing_x) * share_x);
	}

	return vec3(smoothstep(0.3, 0.7, mix(facing_z, facing_x, share_x)), rise);
}


// Normal (mundo) das serras com as ravinas pintadas: a luz quebra em cristas e sulcos que a malha
// grossa do horizonte não tem. share: mountain_detail_share.
vec3 mountain_relief_normal(vec3 point, vec3 up, float share) {
	// No chão manso o relevo pintado vale zero (steep): sem as leituras dele.
	if (up.y >= 0.95) {
		return normalize(up);
	}

	float step = 12.0;
	float steep = 1.0 - smoothstep(0.5, 0.95, up.y);
	vec2 rise = mountain_ravines(point, up, step).yz;
	float strength = mountain_relief_strength * share * steep / step;

	return normalize(up - vec3(rise.x, 0.0, rise.y) * strength);
}


// Relva do alto das serras mais fria e escura (o capim de longe, far_grass.gdshader, usa o mesmo).
vec3 alpine_shade(vec3 color, float height, float camera_distance) {
	float share = mountain_detail_share(camera_distance);
	float alpine = smoothstep(alpine_from, alpine_to, height) * share;

	return color * mix(vec3(1.0), alpine_tint, alpine);
}


// Cor das serras de longe por cima do chão pintado: relva fria no alto, mata, paredão com
// ravinas e borda de pincel, pico claro.
vec3 apply_mountain_detail(
		vec3 ground, vec3 cliff, vec3 point, vec3 up, float camera_distance, inout vec3 lean) {
	float share = mountain_detail_share(camera_distance);
	float steep = 1.0 - smoothstep(0.6, 0.88, up.y);
	float crag = mountain_crag(point.xz);
	float ravine = mountain_ravines(point, up, 0.0).x;
	float canopy_noise = texture(detail_noise, point.xz * 0.006 + vec2(0.11, 0.83)).r;
	float rock_edge = crag * 0.45 + steep * 0.75 + (ravine - 0.5) * 0.25 - 0.62;
	// Borda de pincel: nítida de perto e nunca mais fina que um pixel (longe não serrilha).
	float edge_width = max(fwidth(rock_edge), 0.03);
	float rock_face = smoothstep(-edge_width, edge_width, rock_edge) * smoothstep(0.0, 0.15, steep);
	float below_peaks = 1.0 - smoothstep(peak_height_from - 40.0, peak_height_from, point.y);
	float canopy = smoothstep(0.55, 0.75, canopy_noise) * (1.0 - rock_face);
	float peak = smoothstep(peak_height_from, peak_height_full, point.y + (crag - 0.5) * 30.0);
	vec3 detailed = ground;

	detailed = mix(detailed, canopy_color * (0.8 + 0.4 * crag), canopy * below_peaks * 0.4);
	detailed = mix(detailed, cliff, rock_face);
	lean *= mix(1.0, rock_face, share);
	detailed = mix(detailed, peak_color * (0.86 + 0.14 * ravine), peak * (1.0 - steep * 0.45));

	return alpine_shade(mix(ground, detailed, share), point.y, camera_distance);
}

bool is_in_grid(vec2 texel, vec4 rect) {
	return all(greaterThan(texel, vec2(0.0))) && all(lessThan(texel, rect.zw - vec2(1.0)));
}


// A estrada entre lugares que passa no ponto, nas contas de WildsTrails.spot_at.
vec4 trail_at(vec2 world_xz) {
	vec2 texel = (world_xz - trail_rect.xy) / trail_rect.z;

	if (trail_rect.w < 1.0 || !is_in_grid(texel, trail_rect.wwww)) {
		return vec4(20.0, 0.0, 0.0, 0.0);
	}

	vec3 cell = textureLod(trail_map, (texel + 0.5) / trail_rect.w, 0.0).rgb * 255.0;
	float side = (cell.r - 127.5) * 0.2;
	float edge = cell.g * 0.12 - 9.0;
	float half_width = cell.b * 0.1;

	if (edge < 4.0) {
		edge = max(abs(side) - half_width, edge - 2.5);
	}

	// A pista da Old Barrow: duas faixas socadas com relva no meio.
	if (half_width >= 6.0) {
		return vec4(max(edge, 2.6 - abs(side)), side, 30.0, 0.0);
	}

	return vec4(edge, side, 100.0, 0.0);
}


// O ponto na estrada mais perto: a que liga os lugares do andar, a da boca da vila inicial ou a rua
// do lugar mais perto; longe de todas, só a distância (o resto não importa).
vec4 road_at(vec2 world_xz) {
	vec2 texel = world_xz - road_rect.xy;
	vec2 place_texel = world_xz - place_rect.xy;
	vec4 nearest = trail_at(world_xz);

	if (is_in_grid(texel, road_rect)) {
		vec4 town_road = textureLod(road_map, (texel + 0.5) / road_rect.zw, 0.0);

		nearest = town_road.r < nearest.r ? town_road : nearest;
	}

	if (is_in_grid(place_texel, place_rect)) {
		vec4 street = vec4(textureLod(place_map, (place_texel + 0.5) / place_rect.zw, 0.0).rgb, 1.0);

		nearest = street.r < nearest.r ? street : nearest;
	}

	return nearest;
}


// Rua de pedra de cidade e vila: lajes assentadas na terra, meio-fio claro, o meio mais
// gasto que a beira e musgo nas juntas perto dela. road: road_at (r negativo dentro).
vec3 apply_street(vec3 ground, vec3 worn_meadow, vec4 road, vec2 world_xz, float wobble, float fine) {
	float edge = road.r + (fine - 0.5) * 0.06;
	float softness = max(0.05, fwidth(road.r));
	float inside = 1.0 - smoothstep(-softness, softness, edge);
	float verge = 1.0 - smoothstep(0.1, 1.3, edge + (wobble - 0.5) * 0.8);
	vec3 paving = texture(place_paving, world_xz * place_paving_scale).rgb;
	float stone = smoothstep(0.13, 0.22, dot(paving, vec3(0.3, 0.6, 0.1)));
	float near_edge = smoothstep(-1.9, -0.3, road.r);
	float curb = smoothstep(-place_curb_width - softness, -place_curb_width + softness, edge);

	paving *= mix(1.5, 1.12, near_edge) * (0.82 + 0.36 * wobble);
	paving = mix(paving, place_moss_color * 0.5, (1.0 - stone) * near_edge * (0.35 + 0.65 * fine));
	paving = mix(paving, place_curb_color * (0.7 + 0.5 * fine), curb);
	paving *= mix(0.62, 1.0, smoothstep(0.0, 0.09, abs(edge + place_curb_width)));
	ground = mix(ground, worn_meadow, verge * 0.9);

	return mix(ground, paving, inside);
}


// Pista de uma estrada por cima da relva. road: road_at; detail: ground_detail; wobble e fine: ruídos
// do chão (0 a 1); worn_meadow: a relva pisada da beira e do meio dos sulcos.
vec3 apply_road(vec3 ground, vec3 worn_meadow, vec4 road, vec4 detail, float wobble, float fine) {
	float ragged_edge = road.r + (fine - 0.5) * 1.1 + (detail.g - 0.5) * 0.4;
	float softness = max(0.06, fwidth(road.r));
	float inside = 1.0 - smoothstep(-softness, softness, ragged_edge);
	float verge = 1.0 - smoothstep(0.2, 1.9, ragged_edge);
	float offset = abs(road.g + (wobble - 0.5) * 1.4);
	float from_rut = abs(offset - rut_offset) + (detail.g - 0.5) * 0.14;
	float has_ruts = smoothstep(paving_until - 2.0, paving_until + 6.0, road.b);
	float rut = (1.0 - smoothstep(0.1, 0.26, from_rut)) * has_ruts;
	float rut_lip = smoothstep(0.2, 0.3, from_rut) * (1.0 - smoothstep(0.34, 0.52, from_rut)) * has_ruts;
	float strip = 1.0 - smoothstep(0.1, 0.34, offset - 0.18 + (fine - 0.5) * 0.9 + (detail.r - 0.5) * 0.5);
	float tone = cel_bands(detail.g * 0.75 + wobble * 0.35 - 0.05, 4.0);
	float stone = smoothstep(0.56, 0.6, detail.b) * smoothstep(-2.4, -0.6, road.r + has_ruts - 1.0 + fine);
	float stone_shadow = (1.0 - smoothstep(0.3, 0.44, detail.b)) * smoothstep(-2.4, -0.6, road.r + fine);
	float paving = 1.0 - smoothstep(-1.0, 1.0, road.b - paving_until + (fine - 0.5) * 9.0 + (wobble - 0.5) * 6.0);
	float slab = smoothstep(0.25, 0.5, detail.a) * paving;
	vec3 dirt = mix(road_shadow_color, road_light_color, tone);

	dirt *= 1.0 - 0.34 * rut;
	dirt *= 1.0 + 0.12 * rut_lip;
	dirt *= 1.0 - 0.45 * stone_shadow;
	dirt = mix(dirt, pebble_color * detail.b, stone);
	dirt = mix(dirt, paving_color * (detail.a * 1.15 - 0.1), slab);
	dirt = mix(dirt, worn_meadow, strip * smoothstep(strip_from - 8.0, strip_from + 8.0, road.b) * (1.0 - rut));
	ground = mix(ground, worn_meadow, verge * 0.85);
	// Degrau da relva para a pista: a borda dela faz uma sombra fina na terra.
	dirt *= mix(0.72, 1.0, smoothstep(0.0, 0.22, -ragged_edge));

	return mix(ground, dirt, inside);
}


// A relva pintada do ponto, sem a textura de perto: o capim de longe (far_grass.gdshader) vira esta cor.
vec3 wilds_meadow_color(vec2 world_xz, vec3 biome_color, float camera_distance) {
	float macro_primary = textureLod(detail_noise, world_xz * 0.0045 + vec2(0.13, 0.29), 0.0).r;
	float macro_secondary = textureLod(detail_noise, rotate_plane(world_xz, 0.65) * 0.0075 + vec2(0.57, 0.19), 0.0).r;
	float mid_mottle = textureLod(detail_noise, rotate_plane(world_xz, -0.45) * 0.024 + vec2(0.37, 0.61), 0.0).r;
	vec3 variation = painterly_variation(macro_primary, macro_secondary, mid_mottle, 0.5);
	float far_grass_fade = smoothstep(far_grass_from, far_grass_to, camera_distance);
	vec3 distant_grass = far_grass_color(biome_color, variation, 0.5, 0.5, macro_primary, 0.0);

	return mix(biome_color * variation, distant_grass, far_grass_fade * far_grass_strength);
}


vec3 cliff_dice(vec2 cell) {
	vec3 mixed = fract(cell.xyx * vec3(0.1031, 0.103, 0.0973));

	mixed += dot(mixed, mixed.yxz + 33.33);

	return fract((mixed.xxy + mixed.yzz) * mixed.zyx);
}


// Rocha lascada: cada célula é um plano inclinado e fica o mais alto, então as faces se encontram em
// quinas de verdade, sem rejunte. xy = para onde a face pende (-1 a 1), z = tom, w = folga até a quina.
vec4 cliff_facet(vec2 at) {
	vec2 cell = floor(at);
	vec3 found = vec3(0.5);
	float highest = -8.0;
	float second = -8.0;

	for (int row = -1; row <= 1; row++) {
		for (int column = -1; column <= 1; column++) {
			vec2 there = cell + vec2(float(column), float(row));
			vec3 dice = cliff_dice(there);
			vec2 away = at - there - 0.1 - 0.8 * dice.xy;
			vec2 tilt = fract(dice.zx * 7.3) * 2.0 - 1.0;
			float height = dice.z * 0.3 - dot(tilt, away) * 0.45 - dot(away, away) * 0.8;

			if (height > highest) {
				second = highest;
				highest = height;
				found = vec3(tilt, dice.y);
			} else if (height > second) {
				second = height;
			}
		}
	}

	return vec4(found, highest - second);
}


// A pele da rocha a poucos passos: camadas deitadas de grossura desigual, com a borda de cima gasta e a
// reentrância embaixo, e fendas que descem e somem. x = claro e escuro, y = quanto a pedra pende para
// cima ali, z = fundo de fenda, w = o que sobra do contorno das faces (quebrado, nunca um fio inteiro).
vec4 cliff_skin(vec2 at) {
	float broad = texture(detail_noise, at * vec2(0.043, 0.058) + vec2(0.2, 0.9)).r;
	float ragged = texture(detail_noise, at * vec2(0.33, 0.21) + vec2(0.5, 0.1)).r;
	float crumbs = texture(detail_noise, at * vec2(1.3, 0.9) + vec2(0.8, 0.3)).r;
	float bed = at.y * 0.55 + at.x * 0.07 + (broad - 0.5) * 2.2 + (ragged - 0.5) * 0.5 + (crumbs - 0.5) * 0.1;
	float dice = fract(sin(floor(bed) * 78.233) * 43758.5453);
	float climb = fract(bed);
	// Cada camada aparece só em trechos da parede.
	float shown = smoothstep(0.34, 0.46, texture(detail_noise, vec2(at.x * 0.045 + dice * 7.0, dice * 3.0)).r);
	float recess = (1.0 - smoothstep(0.03, 0.06 + 0.16 * dice, climb)) * shown;
	float lip = smoothstep(0.66, 0.95, climb) * shown;
	float split = texture(detail_noise, at * vec2(0.15, 0.03) + (ragged - 0.5) * 0.07 + vec2(0.37, 0.6)).r - 0.5;
	float is_split = smoothstep(0.46, 0.62, texture(detail_noise, at * 0.027 + vec2(0.15, 0.55)).r);
	float gap = (1.0 - smoothstep(0.003, 0.016, abs(split))) * is_split;
	float hollow = max(recess * 0.75, gap);
	float light = mix(0.88, 1.12, dice) * mix(0.86, 1.14, crumbs) * (1.0 + 0.24 * lip);

	return vec4(light * (1.0 - 0.62 * hollow), lip * 0.7 - recess * 0.8, hollow, smoothstep(0.5, 0.66, ragged));
}


// Rocha íngreme: grandes faces talhadas de alto a baixo, quebradas em menores de perto e juntas em
// maiores ao longe (nunca fica lisa nem vira ruído), sol nas que pendem para cima, sombra fria nas
// outras, quina gasta clara e o alto do paredão mais claro. A conta é feita no plano em pé (z-y ou
// x-y) mais de frente para a ladeira. lean: quanto somar à normal do chão.
vec3 cliff_color(
		vec3 point, vec3 up, vec3 smooth_up, vec3 meadow, float camera_distance, out vec3 lean) {
	// Pela normal lisa: na de cada face, a 45 graus, a escolha pulava de ponto em ponto (chuvisco).
	bool is_facing_x = abs(smooth_up.x) > abs(smooth_up.z);
	vec2 at = is_facing_x ? point.zy + vec2(37.0, 0.0) : point.xy;
	float warp = texture(detail_noise, at * vec2(0.013, 0.008)).r - 0.5;
	float layer = texture(detail_noise, vec2(at.x * 0.0035, at.y * 0.03 + warp * 0.12)).r;
	float moss_noise = texture(detail_noise, at * 0.02 + vec2(0.71, 0.33)).r;
	float grain = texture(detail_noise, at * vec2(0.37, 0.11)).r;
	// A quina quebra em trechos curtos, sem régua e sem escorrer.
	vec2 jag = vec2(texture(detail_noise, at * 0.13 + 0.4).r, texture(detail_noise, at * 0.13 + vec2(0.9, 0.2)).r) - 0.5;
	vec2 bent = at + vec2(warp * 3.0, warp * 2.0) + jag * 1.6;
	float small_share = 1.0 - smoothstep(45.0, 130.0, camera_distance);
	float middle_share = 1.0 - smoothstep(220.0, 700.0, camera_distance);
	float large_share = smoothstep(60.0, 260.0, camera_distance);
	vec4 middle = middle_share > 0.0 ? cliff_facet(bent * vec2(0.125, 0.058)) : vec4(0.0, 0.0, 0.5, 1.0);
	vec4 small = small_share > 0.0 ? cliff_facet(bent * vec2(0.4, 0.21) + 11.0) : vec4(0.0, 0.0, 0.5, 1.0);
	vec4 large = large_share > 0.0 ? cliff_facet(bent * vec2(0.034, 0.017) + 5.0) : vec4(0.0, 0.0, 0.5, 1.0);
	// A poucos passos a face de 3 m ficava lisa e mole: lascas de um palmo e veios que descem por ela.
	float chip_share = 1.0 - smoothstep(9.0, 30.0, camera_distance);
	vec4 chip = chip_share > 0.0 ? cliff_facet(bent * vec2(1.15, 0.52) + 23.0) : vec4(0.0, 0.0, 0.5, 1.0);
	float vein = chip_share > 0.0 ? texture(detail_noise, at * vec2(1.7, 0.21) + warp).r : 0.5;
	vec2 tilt = middle.xy * middle_share + small.xy * 0.8 * small_share + large.xy * 0.75 * large_share
			+ chip.xy * 0.45 * chip_share;
	float tone = 0.5 + (middle.z - 0.5) * 0.5 * middle_share + (small.z - 0.5) * 0.42 * small_share
			+ (large.z - 0.5) * 0.45 * large_share + (chip.z - 0.5) * 0.24 * chip_share + tilt.y * 0.24;
	float skin_share = 1.0 - smoothstep(22.0, 75.0, camera_distance);
	vec4 skin = skin_share > 0.0 ? cliff_skin(at) : vec4(1.0, 0.0, 0.0, 1.0);

	tilt.y += skin.y * skin_share;

	// Largura da quina e da fresta: de perto, a de um risco de pincel.
	float line = mix(0.3, 1.0, smoothstep(4.0, 45.0, camera_distance));
	// A quina gasta pega luz: fina de perto, some antes de virar chuvisco.
	float worn = (1.0 - smoothstep(0.0, 0.035 * line, middle.w)) * (1.0 - smoothstep(60.0, 160.0, camera_distance))
			+ (1.0 - smoothstep(0.0, 0.03 * line, small.w)) * 0.25 * (1.0 - smoothstep(20.0, 50.0, camera_distance));
	worn *= mix(1.0, skin.w * 0.8, skin_share);

	float moss = smoothstep(0.55, 0.63, moss_noise + (grain - 0.5) * 0.16 * small_share) * smoothstep(0.52, 0.68, up.y + 0.2 * tilt.y);
	vec3 color = mix(cliff_dark_color, cliff_light_color, smoothstep(0.08, 0.92, tone));

	color *= mix(vec3(1.07, 1.0, 0.92), vec3(0.86, 0.93, 1.05), smoothstep(0.35, 0.65, layer));
	color *= mix(1.0, 0.86 + 0.28 * grain, small_share);
	// A fresta entre duas faces fica na sombra; a quina gasta, logo ao lado, pega a luz.
	color *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.09 * line, small.w)) * small_share;
	color *= 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.05, chip.w)) * chip_share;
	color *= mix(1.0, mix(0.91, 1.07, smoothstep(0.3, 0.7, vein)), chip_share);
	color *= mix(1.0, skin.x, skin_share);
	color = mix(color, cliff_top_color, clamp(worn * 0.38 + smoothstep(0.3, 0.75, up.y) * 0.3, 0.0, 0.6));
	color = mix(color, meadow * 0.85, moss * 0.6 * middle_share);

	// Musgo de parede: pega na borda das camadas e nas fendas, em manchas, e escorre um pouco.
	float damp = smoothstep(0.5, 0.64, moss_noise * 0.7 + grain * 0.3);
	float hold = clamp(max(skin.y * 1.6, skin.z * 0.7) + smoothstep(0.1, 0.7, tilt.y) * 0.5, 0.0, 1.0);

	color = mix(color, meadow * vec3(0.62, 0.6, 0.5), damp * hold * 0.75 * skin_share);
	lean = (is_facing_x ? vec3(0.0, tilt.y * 0.8, tilt.x) : vec3(tilt.x, tilt.y * 0.8, 0.0)) * cliff_relief;

	return color;
}


// Normal do chão com a parede em planos: na rocha, a face de verdade de cada triângulo, sem a luz
// arredondada de vértice a vértice; na relva e bem longe, a normal lisa.
vec3 chiselled_normal(vec3 point, vec3 smooth_up, vec3 to_camera) {
	vec3 face = normalize(cross(dFdy(point), dFdx(point)));

	// Só se vê o lado de fora: a face olha para a câmera.
	face *= dot(face, to_camera) < 0.0 ? -1.0 : 1.0;

	float share = 1.0 - smoothstep(0.68, 0.84, min(smooth_up.y, face.y));

	share *= 0.75 * (1.0 - smoothstep(260.0, 520.0, length(to_camera)));

	return normalize(mix(smooth_up, face, share));
}


// ground_color: a cor do vértice do pedaço (relva do bioma; alfa = quanto é areia de margem).
// up: a normal da luz (chiselled_normal); smooth_up: a lisa, dos vértices.
// camera_distance: metros até a câmera. lean: o que o relevo pintado da rocha soma à normal.
vec3 wilds_ground_albedo(
		vec3 point,
		vec3 up,
		vec3 smooth_up,
		vec4 ground_color,
		float camera_distance,
		out vec3 lean) {
	vec2 world_xz = point.xz;
	float macro_primary = texture(detail_noise, world_xz * 0.0045 + vec2(0.13, 0.29)).r;
	float macro_secondary = texture(detail_noise, rotate_plane(world_xz, 0.65) * 0.0075 + vec2(0.57, 0.19)).r;
	float mid_mottle = texture(detail_noise, rotate_plane(world_xz, -0.45) * 0.024 + vec2(0.37, 0.61)).r;
	float fine = texture(detail_noise, world_xz * 0.17).r;
	float far_grass_fade = smoothstep(far_grass_from, far_grass_to, camera_distance);
	float bare_patch = smoothstep(0.68, 0.8, mid_mottle * (0.8 + 0.4 * fine)) * bare_patch_share;
	float steepness = 1.0 - smoothstep(
		rock_slope_full, rock_slope_start, up.y + (mid_mottle - 0.5) * 0.12 + (fine - 0.5) * 0.03
	);
	float turf_fade = 1.0 - smoothstep(30.0, 70.0, camera_distance);
	vec4 road = road_at(world_xz);
	vec4 detail = vec4(turf_mean);

	// Longe e fora de estrada a textura pintada não entra na conta: sem a leitura anisotrópica.
	if (turf_fade > 0.0 || road.r < ROAD_REACH) {
		detail = texture(ground_detail, world_xz * detail_scale);
	}

	float turf = (detail.r - turf_mean) * turf_strength * turf_fade;
	vec3 biome_color = pow(ground_color.rgb, vec3(2.2)) * mix(SUNNY_GRASS, vec3(1.0), ground_color.a);
	vec3 variation = painterly_variation(macro_primary, macro_secondary, mid_mottle, fine);
	vec3 meadow = biome_color * variation;

	meadow *= (1.0 + turf * 1.4) * mix(vec3(1.0), vec3(1.2, 1.06, 0.7), max(turf, 0.0));

	if (far_grass_fade > 0.0 && far_grass_strength > 0.0) {
		vec2 wind_axis = normalize(grass_streak_direction);
		vec2 across_axis = vec2(-wind_axis.y, wind_axis.x);
		vec2 streak_warp = vec2(mid_mottle - 0.5, macro_secondary - 0.5) * 0.18;
		vec2 streak_uv = vec2(dot(world_xz, wind_axis) * 0.08, dot(world_xz, across_axis) * 0.34) + streak_warp;
		float streak = texture(detail_noise, streak_uv).r;
		float streak_detail = 1.0 - smoothstep(180.0, 480.0, camera_distance);
		vec3 distant_grass = far_grass_color(
			biome_color, variation, streak, fine, macro_primary, streak_detail
		);

		meadow = mix(meadow, distant_grass, far_grass_fade * far_grass_strength);
	}

	vec3 ground = mix(meadow, bare_soil_color * (0.85 + 0.3 * fine), bare_patch * (1.0 - far_grass_fade * 0.4));
	float grass_mask = smoothstep(0.0, 0.5, road.r) * (1.0 - ground_color.a) * (1.0 - steepness);

	if (road.r < ROAD_REACH) {
		vec3 worn_meadow = mix(meadow, bare_soil_color * (0.9 + detail.g * 0.7), 0.3 + 0.3 * mid_mottle);

		if (road.a > 0.5 && road.b < paving_until) {
			ground = apply_street(ground, worn_meadow, road, world_xz, mid_mottle, fine);
		} else {
			ground = apply_road(ground, worn_meadow, road, detail, mid_mottle, fine);
		}
	}

	ground = mix(ground, biome_color * (0.9 + 0.2 * fine), ground_color.a);
	lean = vec3(0.0);

	float mountain_share = mountain_detail_share(camera_distance);
	vec3 cliff = ground;

	if (steepness > 0.0 || (mountain_share > 0.0 && up.y < 0.88)) {
		cliff = cliff_color(point, up, smooth_up, meadow, camera_distance, lean);
		ground = mix(ground, cliff, steepness);
		lean *= max(steepness, mountain_share);
	}

	ground = mix(apply_near_detail(ground, world_xz, camera_distance, grass_mask), ground, steepness);

	// De perto as serras valem zero: sem as quatro leituras delas.
	if (mountain_share > 0.0) {
		ground = apply_mountain_detail(ground, cliff, point, up, camera_distance, lean);
	}

	return apply_distant_haze(ground, point, camera_distance);
}
