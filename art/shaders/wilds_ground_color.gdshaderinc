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
#include "res://art/shaders/cloud_shadow.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
// A pele das falésias de perto (tools_src/bake_cliff_skin.py): r tom, g musgo, ba para onde a pedra pende.
global uniform sampler2D cliff_detail : repeat_enable, filter_linear_mipmap_anisotropic;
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
uniform vec3 grass_sun_tip_color : source_color = vec3(0.72, 0.92, 0.32);
// Relva de referência do campo (WildsChunkBuilder.MEADOW_GRASS), para escalar a paleta por bioma.
uniform vec3 meadow_reference_color : source_color = vec3(0.36, 0.66, 0.2);
// Puxa a relva do bioma do verde-esmeralda para o verde de sol; a mesma em grass_blades.gdshader.
const vec3 SUNNY_GRASS = vec3(0.98, 1.0, 1.0);
const vec3 RIPE_CROP = vec3(1.16, 1.0, 0.88);
// Manchas largas de cor sobre a relva: verde-amarelado, verde fundo e capim quente de sol.
uniform vec3 patch_yellow_green_tint = vec3(1.26, 1.16, 0.64);
uniform vec3 patch_deep_green_tint = vec3(0.66, 0.82, 0.68);
uniform vec3 patch_sun_dried_tint = vec3(1.3, 1.06, 0.64);
// Contraste de massas grandes no prado, compartilhado com o capim de longe.
uniform float meadow_mass_strength : hint_range(0.0, 1.0) = 0.85;
// Peso da face grande da falésia contra a textura de lascas à média distância.
uniform float cliff_plane_strength : hint_range(0.0, 1.0) = 0.75;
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
uniform float peak_height_from = 215.0;
uniform float peak_height_full = 300.0;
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


// Manchas amplas de terra fresca e capim de sol, com as mesmas três leituras do terreno.
// Esta camada não altera a altura, a máscara de margem, as estradas ou a distribuição de plantas.
// Perto da personagem deixa o capim tridimensional predominar; no trigo não muda a cor da lavoura.
vec3 meadow_mass_tint(float primary, float secondary, float mottles, vec3 biome_color, float camera_distance) {
	float mass = primary * 0.76 + secondary * 0.24;
	float cool = 1.0 - smoothstep(0.37, 0.56, mass);
	float warm = smoothstep(0.47, 0.66, mass);
	float dry = smoothstep(0.53, 0.73, secondary * 0.68 + mottles * 0.32);
	vec3 tint = mix(vec3(1.0), vec3(0.72, 0.76, 0.94), cool);
	tint = mix(tint, vec3(1.07, 1.025, 0.96), warm);
	tint *= mix(vec3(1.0), vec3(1.12, 0.94, 0.82), dry);
	float strength = meadow_mass_strength * smoothstep(12.0, 44.0, camera_distance)
			* (1.0 - crop_share(biome_color));

	return mix(vec3(1.0), tint, strength);
}


// A cor pintada no chão do pedaço, à luz do dia: relva fresca, e a lavoura madura mais quente.
vec3 sunlit_biome(vec3 painted) {
	vec3 plain = pow(painted, vec3(2.2));

	return plain * mix(SUNNY_GRASS * golden_green(), RIPE_CROP, crop_share(plain * RIPE_CROP));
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
	// Não pode chamar-se blade_height: far_grass.gdshader tem um uniform com esse nome, o Godot lia ele
	// no lugar desta conta, e toda lâmina saía mais clara que o chão.
	float tuft = clamp(mix(0.55, pattern, detail_share), 0.0, 1.0);
	float sun_glint = smoothstep(0.54, 0.88, streak * 0.7 + macro_primary * 0.3);
	vec3 tip_mix = mix(grass_tip_color, grass_sun_tip_color, sun_glint * (0.28 + 0.32 * detail_share));
	vec3 canopy = mix(grass_root_color, tip_mix, smoothstep(0.18, 0.86, tuft));
	vec3 soft_variation = mix(vec3(1.0), variation, 0.5);

	return mix(canopy * biome_tint, biome_color * (0.72 + 0.5 * tuft), crop_share(biome_color))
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
	// Só nos cumes altos e em borda larga e torta: a 150 m a troca riscava em nível a serra do lago inteira.
	float peak = smoothstep(
		peak_height_from, peak_height_full, point.y + (crag - 0.5) * 30.0 + (canopy_noise - 0.5) * 110.0
	);
	vec3 detailed = ground;

	detailed = mix(detailed, canopy_color * (0.8 + 0.4 * crag), canopy * below_peaks * 0.4);
	detailed = mix(detailed, cliff, rock_face);
	lean *= mix(1.0, rock_face, share);
	detailed = mix(detailed, peak_color * (0.86 + 0.14 * ravine), peak * (1.0 - steep * 0.85));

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
vec3 apply_street(vec3 ground, vec3 worn_meadow, vec4 road, vec2 world_xz, float wobble, float fine, vec2 road_footprint) {
	// O passo em metros de um pixel na pista: longe, a pedra deve ler como um
	// plano, não como uma calçada salpicada. Nenhuma textura ou coordenada nova.
	float footprint = max(road_footprint.x, road_footprint.y);
	float close_detail = 1.0 - smoothstep(0.1, 0.45, footprint);
	float edge = road.r + (fine - 0.5) * mix(0.02, 0.08, close_detail);
	float softness = max(0.05, road_footprint.x);
	float inside = 1.0 - smoothstep(-softness, softness, edge);
	float verge = 1.0 - smoothstep(0.1, 1.3, edge + (wobble - 0.5) * 0.8);
	vec3 paving = texture(place_paving, world_xz * place_paving_scale).rgb;
	float stone = smoothstep(0.13, 0.22, dot(paving, vec3(0.3, 0.6, 0.1)));
	float near_edge = smoothstep(-1.9, -0.3, road.r);
	float curb = smoothstep(-place_curb_width - softness, -place_curb_width + softness, edge);

	// O meio mais gasto lê como pedra clara; nas juntas da margem a umidade
	// mancha de oliva. A calçada não perde o meio-fio, só o branco uniforme.
	float stone_wear = smoothstep(0.25, 0.75, wobble);
	paving *= mix(1.28, 1.10, near_edge) * mix(0.85, 1.10, stone_wear)
			* mix(1.0, 0.94 + 0.12 * fine, close_detail);
	paving *= vec3(0.98, 1.0, 1.045);
	float moss = (1.0 - stone) * near_edge * (0.28 + 0.65 * wobble);
	paving = mix(paving, place_moss_color * 0.6, moss * mix(0.55, 1.0, close_detail));
	vec3 curb_color = place_curb_color * (0.84 + 0.22 * wobble)
			* mix(1.0, 0.92 + 0.16 * fine, close_detail);
	paving = mix(paving, curb_color, curb);
	paving *= mix(0.78, 1.0, smoothstep(0.0, 0.11, abs(edge + place_curb_width)));
	ground = mix(ground, worn_meadow, verge * (0.60 + 0.25 * wobble));

	return mix(ground, paving, inside);
}


// Pista de uma estrada por cima da relva. road: road_at; detail: ground_detail; wobble e fine: ruídos
// do chão (0 a 1); worn_meadow: a relva pisada da beira e do meio dos sulcos.
vec3 apply_road(vec3 ground, vec3 worn_meadow, vec4 road, vec4 detail, float wobble, float fine, vec2 road_footprint) {
	// Usamos os mesmos dois ruídos e a mesma textura: de perto há grãos,
	// pedrinhas e dois sulcos; na paisagem sobressaem manchas largas de terra.
	float footprint = max(road_footprint.x, road_footprint.y);
	float close_detail = 1.0 - smoothstep(0.1, 0.45, footprint);
	float ragged_edge = road.r + (wobble - 0.5) * 0.72
			+ (fine - 0.5) * mix(0.38, 0.58, close_detail)
			+ (detail.g - 0.5) * mix(0.08, 0.20, close_detail);
	float softness = max(0.12, road_footprint.x * 1.1);
	float inside = 1.0 - smoothstep(-softness, softness, ragged_edge);
	float verge = 1.0 - smoothstep(0.12, 1.85, ragged_edge + (wobble - 0.5) * 0.32);
	float offset = abs(road.g + (wobble - 0.5) * 0.72);
	float from_rut = abs(offset - rut_offset) + (detail.g - 0.5) * 0.10;
	float has_ruts = smoothstep(paving_until - 2.0, paving_until + 6.0, road.b);
	// O lado e a distância da borda dão a largura local da pista.
	// A trilha estreita continua de terra, sem virar duas linhas de trilho;
	// na rua carroçável os sulcos continuam visíveis.
	float wheel_read = mix(0.12, 1.0, smoothstep(1.75, 2.7, abs(road.g) - road.r));
	float rut = (1.0 - smoothstep(0.11, 0.31, from_rut)) * has_ruts * wheel_read;
	float rut_lip = smoothstep(0.22, 0.32, from_rut) * (1.0 - smoothstep(0.38, 0.54, from_rut)) * has_ruts * wheel_read;
	float strip = 1.0 - smoothstep(0.08, 0.40, offset - 0.12 + (fine - 0.5) * 0.55 + (detail.r - 0.5) * 0.34);
	float patch_tone = smoothstep(0.28, 0.68, wobble * 0.65 + fine * 0.35);
	float broad_tone = mix(0.38, 0.82, patch_tone);
	float grain_tone = smoothstep(0.14, 0.86, detail.g);
	float tone = mix(broad_tone, grain_tone, 0.40 * close_detail);
	float stone = smoothstep(0.56, 0.64, detail.b) * smoothstep(-2.4, -0.6, road.r + has_ruts - 1.0 + fine);
	float stone_shadow = (1.0 - smoothstep(0.25, 0.48, detail.b)) * smoothstep(-2.4, -0.6, road.r + fine);
	float paving = 1.0 - smoothstep(-1.0, 1.0, road.b - paving_until + (fine - 0.5) * 9.0 + (wobble - 0.5) * 6.0);
	float slab = smoothstep(0.25, 0.5, detail.a) * paving;
	vec3 dirt = mix(road_shadow_color, road_light_color, tone);

	// Poeira de terra clara, menos alaranjada no panorama. O sulco ainda
	// existe, porém o seu contorno e as pedras não cintilam a quilômetros.
	dirt *= mix(vec3(1.035, 1.06, 1.13), vec3(1.0), close_detail)
			* mix(vec3(0.97, 0.98, 1.0), vec3(1.04, 1.035, 1.045), patch_tone);
	// No panorama a poeira perde um pouco de croma, conservando o seu valor.
	// A terra próxima conserva o tom quente de argila e as pedras visíveis.
	float dirt_value = dot(dirt, vec3(0.2126, 0.7152, 0.0722));
	dirt = mix(dirt, vec3(dirt_value), mix(0.24, 0.05, close_detail));
	dirt *= 1.0 - mix(0.14, 0.25, close_detail) * rut;
	dirt *= 1.0 + mix(0.035, 0.085, close_detail) * rut_lip;
	dirt *= 1.0 - mix(0.08, 0.23, close_detail) * stone_shadow;
	dirt = mix(dirt, pebble_color * detail.b, stone * mix(0.22, 1.0, close_detail));
	dirt = mix(dirt, paving_color * (detail.a * 1.15 - 0.1), slab);
	// Capim central em manchas de terra pisada, não uma risca verde uniforme.
	float strip_wear = mix(0.18, 0.78, smoothstep(0.42, 0.66, wobble * 0.55 + fine * 0.45));
	dirt = mix(dirt, worn_meadow, strip * strip_wear * mix(0.4, 1.0, wheel_read)
			* smoothstep(strip_from - 8.0, strip_from + 8.0, road.b) * (1.0 - rut));
	// Pintura da relva avançando um pouco para a terra em trechos, sem mudar
	// a borda física, o leito ou onde a grama de verdade pode nascer.
	float grass_bite = smoothstep(0.38, 0.66, wobble * 0.6 + fine * 0.4);
	float inner_fringe = 1.0 - smoothstep(0.06, 0.9, -ragged_edge);
	dirt = mix(dirt, worn_meadow, inner_fringe * grass_bite * 0.58);
	ground = mix(ground, worn_meadow, verge * mix(0.50, 0.88, smoothstep(0.28, 0.76, wobble)));
	// Penumbra do bordo curta e irregular onde a relva toca a terra.
	dirt *= mix(0.83 + 0.06 * wobble, 1.0, smoothstep(0.0, 0.34, -ragged_edge));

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

	return mix(biome_color * variation, distant_grass, far_grass_fade * far_grass_strength)
			* meadow_mass_tint(macro_primary, macro_secondary, mid_mottle, biome_color, camera_distance);
}


// Um degrau da textura esculpida: number 0 cobre 8 m, cada um seguinte três vezes mais. O passo do pixel
// vem de fora (textureGrad): na troca de degrau o da própria leitura daria um risco.
vec4 cliff_carving(vec2 at, float number, vec2 across, vec2 down) {
	float size = 8.0 * pow(3.0, number);

	return textureGrad(cliff_detail, at / size + number * vec2(0.37, 0.61), across / size, down / size);
}


// Rocha íngreme: a mesma pedra esculpida (lascas, camadas, fendas) em qualquer distância. De perto o
// desenho de 8 m, ao longe um cada vez maior, sempre com o seguinte por cima quebrando a repetição:
// o paredão nunca fica liso nem vira ruído. A leitura é feita no plano em pé (z-y ou x-y) mais de
// frente para a ladeira. lean: quanto somar à normal do chão.
vec3 cliff_color(
		vec3 point, vec3 up, vec3 smooth_up, vec3 meadow, float camera_distance, out vec3 lean) {
	// Pela normal lisa: na de cada face, a 45 graus, a escolha pulava de ponto em ponto (chuvisco).
	bool is_facing_x = abs(smooth_up.x) > abs(smooth_up.z);
	vec2 at = is_facing_x ? point.zy + vec2(37.0, 0.0) : point.xy;
	float warp = texture(detail_noise, at * vec2(0.013, 0.008)).r - 0.5;
	float layer = texture(detail_noise, vec2(at.x * 0.0035, at.y * 0.03 + warp * 0.12)).r;
	float moss_noise = texture(detail_noise, at * 0.02 + vec2(0.71, 0.33)).r;
	vec2 wall = vec2(at.x, -at.y);
	// Dos dois planos, para o passo do pixel não saltar onde um cede ao outro.
	vec3 step_x = dFdx(point);
	vec3 step_y = dFdy(point);
	vec2 across = vec2(is_facing_x ? step_x.z : step_x.x, -step_x.y);
	vec2 down = vec2(is_facing_x ? step_y.z : step_y.x, -step_y.y);
	float level = clamp(log(max(camera_distance, 1.0) / 38.0) / log(3.0), 0.0, 3.0);
	float number = floor(level);
	float change = smoothstep(0.3, 0.9, level - number);
	vec4 middle = cliff_carving(wall, number + 1.0, across, down);
	vec4 skin = mix(cliff_carving(wall, number, across, down), middle, change);
	vec4 bulk = mix(middle, cliff_carving(wall, number + 2.0, across, down), change);
	// Ao longe ler primeiro os grandes planos do paredão; as lascas e musgos de perto
	// permanecem. A textura bulk já é lida acima, portanto não há amostragem nova.
	float mass = cliff_plane_strength * smoothstep(7.0, 40.0, camera_distance);
	vec2 fine_tilt = (skin.ba - 0.5) * 1.7;
	vec2 broad_tilt = (bulk.ba - 0.5) * 1.2;
	vec2 tilt = fine_tilt + broad_tilt;
	float near_share = 1.0 - smoothstep(220.0, 700.0, camera_distance);
	float old_face = smoothstep(0.08, 0.92, 0.5 + tilt.y * 0.12);
	float broad_face = smoothstep(0.1, 0.9, 0.5 + broad_tilt.y * 0.8 + (bulk.r - 0.5) * 0.4);
	vec3 color = mix(cliff_dark_color, cliff_light_color, mix(old_face, broad_face, mass));

	color *= mix(vec3(1.07, 1.0, 0.92), vec3(0.86, 0.93, 1.05), smoothstep(0.35, 0.65, layer));
	color *= mix(0.08 + 1.84 * skin.r, 0.65 + 0.7 * skin.r, mass)
			* (0.4 + 1.2 * bulk.r);
	color = mix(color, cliff_top_color, smoothstep(0.3, 0.75, up.y)
			* 0.3 * mix(1.0, 0.6 + 0.8 * broad_face, mass));

	float moss = smoothstep(0.55, 0.63, moss_noise + (skin.r - 0.5) * 0.3) * smoothstep(0.52, 0.68, up.y + 0.2 * tilt.y);

	color = mix(color, meadow * 0.85, moss * 0.6 * near_share);

	// Musgo de parede: o que a pedra segura (textura), em manchas largas.
	float damp = smoothstep(0.42, 0.62, moss_noise);

	color = mix(color, meadow * vec3(0.62, 0.62, 0.5), clamp(skin.g + bulk.g * 0.6, 0.0, 1.0) * damp * 0.85 * near_share);
	// Menos serrilhado de microfaces na silhueta, mesmo relevo grosso e mesma malha.
	tilt = mix(tilt, fine_tilt * 0.5 + broad_tilt * 1.25, mass);
	lean = (is_facing_x ? vec3(0.0, tilt.y * 0.8, tilt.x) : vec3(tilt.x, tilt.y * 0.8, 0.0)) * cliff_relief;

	return color;
}


// Normal do chão com a parede em planos: na rocha, a face de verdade de cada triângulo, sem a luz
// arredondada de vértice a vértice; na relva e bem longe, a normal lisa.
vec3 chiselled_normal(vec3 point, vec3 smooth_up, vec3 to_camera) {
	vec3 across = cross(dFdy(point), dFdx(point));
	float size = length(across);

	// Na crista do morro, com MSAA, o ponto não muda de um pixel ao outro: a face não existe, e a
	// normal de zero virava NaN, que o brilho espalhava numa bola branca.
	if (!(size > 1e-9)) {
		return smooth_up;
	}

	vec3 face = across / size;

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
	// Com MSAA, na crista do morro, a cor do vértice sai da beirada do triângulo e passa de zero para
	// baixo: pow dela dava NaN, e o brilho espalhava o pixel numa bola branca.
	ground_color = clamp(ground_color, vec4(0.0), vec4(1.0));

	vec2 world_xz = point.xz;
	float macro_primary = texture(detail_noise, world_xz * 0.0045 + vec2(0.13, 0.29)).r;
	float macro_secondary = texture(detail_noise, rotate_plane(world_xz, 0.65) * 0.0075 + vec2(0.57, 0.19)).r;
	float mid_mottle = texture(detail_noise, rotate_plane(world_xz, -0.45) * 0.024 + vec2(0.37, 0.61)).r;
	float fine = texture(detail_noise, world_xz * 0.17).r;
	float far_grass_fade = smoothstep(far_grass_from, far_grass_to, camera_distance);
	float bare_patch = smoothstep(0.68, 0.8, mid_mottle * (0.8 + 0.4 * fine)) * bare_patch_share;
	float turf_fade = 1.0 - smoothstep(30.0, 70.0, camera_distance);
	vec4 road = road_at(world_xz);
	vec4 detail = vec4(turf_mean);

	// Longe e fora de estrada a textura pintada não entra na conta: sem a leitura anisotrópica.
	if (turf_fade > 0.0 || road.r < ROAD_REACH) {
		detail = texture(ground_detail, world_xz * detail_scale);
	}

	// A face talhada mansa no meio do paredão é pedra com musgo, não um triângulo de relva; de perto a
	// borda entre as duas é roída pelo capim pintado.
	float lie = min(up.y, smooth_up.y + 0.03) + (detail.r - turf_mean) * 0.22 * turf_fade;
	float steepness = 1.0 - smoothstep(
		rock_slope_full, rock_slope_start, lie + (mid_mottle - 0.5) * 0.12 + (fine - 0.5) * 0.03
	);
	// Onde há capim de longe de verdade (far_grass.gdshader, shown_from_to) o chão é liso como a cor que
	// a lâmina copia dele: com o capim pintado por baixo, os vãos entre elas eram riscos escuros.
	float under_blades = smoothstep(20.0, 40.0, camera_distance) * (1.0 - smoothstep(140.0, 190.0, camera_distance));
	float turf = (detail.r - turf_mean) * turf_strength * turf_fade * (1.0 - under_blades);
	float grain = mix(fine, 0.5, under_blades);
	vec3 biome_color = mix(sunlit_biome(ground_color.rgb), pow(ground_color.rgb, vec3(2.2)), ground_color.a);
	vec3 variation = painterly_variation(macro_primary, macro_secondary, mid_mottle, grain);
	vec3 meadow = biome_color * variation;

	meadow *= (1.0 + turf * 1.4) * mix(vec3(1.0), vec3(1.2, 1.06, 0.7), max(turf, 0.0));

	if (far_grass_fade > 0.0 && far_grass_strength > 0.0) {
		vec2 wind_axis = normalize(grass_streak_direction);
		vec2 across_axis = vec2(-wind_axis.y, wind_axis.x);
		vec2 streak_warp = vec2(mid_mottle - 0.5, macro_secondary - 0.5) * 0.18;
		vec2 streak_uv = vec2(dot(world_xz, wind_axis) * 0.08, dot(world_xz, across_axis) * 0.34) + streak_warp;
		float streak = mix(texture(detail_noise, streak_uv).r, 0.5, under_blades);
		float streak_detail = (1.0 - smoothstep(180.0, 480.0, camera_distance)) * (1.0 - under_blades);
		vec3 distant_grass = far_grass_color(
			biome_color, variation, streak, grain, macro_primary, streak_detail
		);

		meadow = mix(meadow, distant_grass, far_grass_fade * far_grass_strength);
	}

	meadow *= meadow_mass_tint(macro_primary, macro_secondary, mid_mottle, biome_color, camera_distance);
	vec3 ground = mix(meadow, bare_soil_color * (0.85 + 0.3 * fine), bare_patch * (1.0 - far_grass_fade * 0.4));
	float grass_mask = smoothstep(0.0, 0.5, road.r) * (1.0 - ground_color.a) * (1.0 - steepness);

	// As derivadas de cada quad devem vir antes do ramo da estrada: a beira
	// pode separar os pixels adjacentes em fluxos divergentes.
	vec2 road_footprint = fwidth(road.rg);

	if (road.r < ROAD_REACH) {
		vec3 worn_meadow = mix(meadow, bare_soil_color * (0.9 + detail.g * 0.7), 0.3 + 0.3 * mid_mottle);

		if (road.a > 0.5 && road.b < paving_until) {
			ground = apply_street(ground, worn_meadow, road, world_xz, mid_mottle, fine, road_footprint);
		} else {
			ground = apply_road(ground, worn_meadow, road, detail, mid_mottle, fine, road_footprint);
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

	return apply_distant_haze(ground * cloud_shade(world_xz), point, camera_distance);
}
