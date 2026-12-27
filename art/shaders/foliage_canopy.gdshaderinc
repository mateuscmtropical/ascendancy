// Folhagem pictórica das copas e moitas do mundo gerado (inspirada em Small Magic):
// - gradiente vertical sobre a altura da copa (verde-frio fundo embaixo, verde-amarelado quente no topo);
// - normal misturada com domo suave para a copa ler como volume pintado, sem facetas duras;
// - iluminação wrap voltada para o sol + translucidez/brilho quente nas bordas iluminadas;
// - balanço suave no vento na mesma direção do grass_blades.gdshader;
// - recorte alfa preservado para cartões de folhas (sem loops).

// Incluído por foliage_canopy.gdshader (de pé), foliage_canopy_solid.gdshader (miolo sem recorte),
// foliage_canopy_fading.gdshader (onde some com a distância), foliage_canopy_falling.gdshader
// (caindo) e os dois *_sooty (a copa queimada que voa, com a fuligem dentro).

#include "res://art/shaders/blast_wind.gdshaderinc"
#include "res://art/shaders/tree_fall.gdshaderinc"
#include "res://art/shaders/distance_fade.gdshaderinc"
#ifndef DISTANCE_FADE
#ifndef SOLID_LEAVES
#include "res://art/shaders/dither.gdshaderinc"
#endif
#endif
#include "res://art/shaders/gloom.gdshaderinc"
#include "res://art/shaders/autumn_grove.gdshaderinc"
#include "res://art/shaders/cloud_shadow.gdshaderinc"
#ifdef SOOTY
#include "res://art/shaders/soot.gdshaderinc"

varying vec3 soot_position;
#endif

uniform sampler2D albedo_texture : source_color, repeat_enable, filter_linear_mipmap;
uniform bool use_albedo_texture = true;
uniform bool use_vertex_color = true;
uniform bool use_alpha_scissor = true;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.2;
uniform vec3 base_albedo_color : source_color = vec3(1.0);
// Altura local da copa para o gradiente vertical (medida do AABB do modelo).
uniform float canopy_min_y = 0.0;
uniform float canopy_max_y = 6.0;
// Paleta pictórica para folhas verdes (base fria/funda -> topo quente/ensolarado).
uniform vec3 bottom_tint = vec3(0.58, 0.72, 0.78);
uniform vec3 top_tint = vec3(1.42, 1.38, 0.64);
// Paleta neutra preservando espécies não verdes (ex.: florada rosa da tree_bloom_1).
uniform vec3 blossom_bottom_tint = vec3(0.76, 0.72, 0.84);
uniform vec3 blossom_top_tint = vec3(1.18, 1.12, 1.04);
// Elevação suave de folhas verdes muito escuras para casar com a referência.
uniform float green_lift : hint_range(0.0, 1.0) = 0.35;
// Mistura da normal da folha com o domo da copa (suaviza os cartões em volume pictórico).
uniform float dome_normal_share : hint_range(0.0, 1.0) = 0.72;
// Massa pictórica à média distância: os cartões continuam detalhados perto da câmera,
// e a resposta original volta antes de trocar a copa pelo atlas de impostores (265 m).
uniform float crown_mass_strength : hint_range(0.0, 1.0) = 1.0;
uniform float crown_dome_target : hint_range(0.0, 1.0) = 0.42;
uniform float crown_diffuse_gain : hint_range(0.0, 1.0) = 0.32;
// Iluminação wrap e translucidez nas bordas contra o sol.
uniform vec3 warm_sun_tint = vec3(1.16, 1.12, 0.76);
uniform vec3 backlight_tint = vec3(1.32, 1.38, 0.56);
// 1 nas espécies que ficam amarelas nos bosques de outono.
uniform float autumn_share : hint_range(0.0, 1.0) = 0.0;
// Semente fixa (ex.: plantas na Old Barrow): usa a posição local/customizada em vez do mundo
// para a cor e a fase do vento não piscarem enquanto o bicho anda.
uniform bool use_fixed_seed = false;
uniform vec2 fixed_seed_xz = vec2(0.0);
// Folhas perto da lente somem em pontilhado (0 = desligado; usado na copa da Old Barrow).
uniform float camera_fade_distance = 0.0;
uniform float translucency_strength : hint_range(0.0, 1.5) = 0.75;
// Vento (mesma direção de art/shaders/grass_blades.gdshader).
uniform vec2 wind_direction = vec2(0.8, 0.6);
uniform float wind_speed = 1.6;
uniform float wind_strength = 0.12;
// Vento de explosão cheio: a copa vai para o lado esta fração da altura dela, até o máximo em metros.
const float BLAST_BEND = 0.42;
const float BLAST_BEND_MOST = 3.0;

varying float canopy_height_share;
varying float crown_edge_share;
varying flat float tree_variation;
varying flat float crown_mass;
varying flat vec4 autumn;
varying flat vec3 under_cloud;
#ifndef SOLID_LEAVES
varying float camera_keep;
#endif


float hash_2d(vec2 point) {
	return fract(sin(dot(point, vec2(12.9898, 78.233))) * 43758.5453);
}


void vertex() {
	mat4 placed = fallen_matrix(MODEL_MATRIX, INSTANCE_CUSTOM);
	float span = max(canopy_max_y - canopy_min_y, 0.01);
	float height_share = clamp((VERTEX.y - canopy_min_y) / span, 0.0, 1.0);
	vec3 canopy_center = vec3(0.0, mix(canopy_min_y, canopy_max_y, 0.45), 0.0);
	vec3 from_center = VERTEX - canopy_center;
	vec3 dome_normal = normalize(from_center + vec3(0.0, 0.001, 0.0));
	vec3 root_world = placed[3].xyz;
	vec2 seed_xz = use_fixed_seed ? (fixed_seed_xz + INSTANCE_CUSTOM.xy) : root_world.xz;
	vec3 vertex_world = (placed * vec4(VERTEX, 1.0)).xyz;
	vec2 wind_axis = normalize(wind_direction);
#ifdef SOOTY
	soot_position = VERTEX;
#endif
	float tree_hash = hash_2d(seed_xz * 0.173);
	float gust_phase = dot(vertex_world.xz, wind_axis) * 0.38 - TIME * wind_speed + tree_hash * TAU;
	float flutter_phase = dot(vertex_world.xz, vec2(-wind_axis.y, wind_axis.x)) * 0.85
		+ TIME * wind_speed * 1.45 + vertex_world.y * 0.6;
	float radial = clamp(length(VERTEX.xz) / max(span * 0.45, 0.5), 0.0, 1.5);
	float sway_weight = smoothstep(0.0, 1.0, height_share) * (0.35 + 0.65 * radial);
	vec2 sway_world = wind_axis * sin(gust_phase) * 0.72
		+ vec2(-wind_axis.y, wind_axis.x) * sin(flutter_phase) * 0.28;
	vec3 sway_offset = vec3(sway_world.x, sin(flutter_phase) * 0.18, sway_world.y)
		* wind_strength * sway_weight;

	if (blast_wind.w > 0.0) {
		vec2 blast = blast_push(root_world.xz) * min(span * length(placed[1].xyz) * BLAST_BEND, BLAST_BEND_MOST);

		// As folhas tremem enquanto o vento empurra.
		blast *= 1.0 + 0.25 * sin(flutter_phase * 3.0 + TIME * 14.0);
		sway_offset += vec3(blast.x, -0.3 * length(blast), blast.y) * smoothstep(0.0, 1.0, height_share);
	}

	// Aplica o vento no espaço local da instância (mantendo compatibilidade com rotação do MultiMesh).
	mat3 inv_basis = mat3(
		normalize(placed[0].xyz),
		normalize(placed[1].xyz),
		normalize(placed[2].xyz)
	);

	VERTEX += transpose(inv_basis) * sway_offset;
	// A posição da câmera principal permanece a mesma no passe de sombra. O efeito não
	// muda a silhueta, o recorte de alfa, o vento nem os vértices.
	float view_distance = length(MAIN_CAM_INV_VIEW_MATRIX[3].xyz - root_world);
	crown_mass = crown_mass_strength * smoothstep(6.0, 24.0, view_distance)
			* (1.0 - smoothstep(180.0, 265.0, view_distance));
	float dome_share = mix(dome_normal_share, max(dome_normal_share, crown_dome_target), crown_mass);
	NORMAL = normalize(mix(NORMAL, dome_normal, dome_share));
	fall_with_tree(MODEL_MATRIX, placed, VERTEX, NORMAL);
	canopy_height_share = height_share;
	crown_edge_share = clamp(length(from_center) / max(span * 0.55, 0.5), 0.0, 1.0);
	tree_variation = tree_hash;
	under_cloud = cloud_shade(root_world.xz);
	autumn = autumn_share > 0.0 ? autumn_of(seed_xz, length(MODEL_MATRIX[1]) / length(MODEL_MATRIX[0])) : vec4(0.0);

#ifdef DISTANCE_FADE
	distance_fade = fade_left(CAMERA_POSITION_WORLD, root_world);
	// A que já sumiu encolhe a nada: a placa não chega a pintar ponto nenhum dela.
	VERTEX *= sign(distance_fade);
#endif
#ifndef SOLID_LEAVES
	camera_keep = (camera_fade_distance > 0.0 && !IN_SHADOW_PASS)
		? smoothstep(camera_fade_distance * 0.4, camera_fade_distance, distance(CAMERA_POSITION_WORLD, vertex_world))
		: 1.0;
#endif
}


void fragment() {
#ifdef DISTANCE_FADE
	if (is_faded(distance_fade, FRAGCOORD.xy)) {
		discard;
	}
#endif
#ifndef SOLID_LEAVES
	if (camera_keep < 0.999 && bayer_4x4(FRAGCOORD.xy) >= camera_keep) {
		discard;
	}
#endif

	vec4 tex = use_albedo_texture ? texture(albedo_texture, UV) : vec4(1.0);
	vec3 vertex_tint = use_vertex_color ? COLOR.rgb : vec3(1.0);
	vec3 base = tex.rgb * vertex_tint * base_albedo_color;
	// Identifica folhas verdes em espaço linear sem alterar floradas (ex.: rosa da tree_bloom_1).
	float greenness = smoothstep(0.0, 0.035, base.g - base.r);
	vec3 lifted_green = base * 1.45 + vec3(0.014, 0.032, 0.004);
	vec3 working_albedo = mix(base, lifted_green, greenness * green_lift);
	float vertical = smoothstep(0.04, 0.94, canopy_height_share);
	vec3 green_gradient = mix(bottom_tint, top_tint, vertical);
	vec3 blossom_gradient = mix(blossom_bottom_tint, blossom_top_tint, vertical);
	vec3 gradient = mix(blossom_gradient, green_gradient, greenness);
	// Sutil variação de tom entre árvores vizinhas (mais dourada ou mais esmeralda).
	vec3 tree_shift = mix(vec3(0.93, 1.01, 0.96), vec3(1.1, 1.04, 0.86), tree_variation * greenness);
	float outer_lift = mix(0.92, 1.08, crown_edge_share);

	tree_shift *= mix(vec3(1.0), golden_green(), greenness);

	// A base interna da copa recebe a cor da penumbra, não só o desenho de cada folha.
	// Sem outra textura ou passe de oclusão, e sem repintar as flores rosas de verde.
	float crown_open = mix(crown_edge_share * 0.6, 1.0, vertical);
	vec3 mass_tint = mix(vec3(0.74, 0.82, 0.94), vec3(1.0), crown_open);
	vec3 canopy_color = working_albedo * gradient * tree_shift * outer_lift;
	canopy_color *= mix(vec3(1.0), mass_tint, crown_mass * greenness);
	ALBEDO = in_gloom(autumn_leaves(canopy_color, autumn) * under_cloud);
#ifndef SOLID_LEAVES
	// De longe a média do mip afina as folhas: o alfa sobe com o nível e a copa segue fechada.
	float coverage = 1.0 + max(textureQueryLod(albedo_texture, UV).x, 0.0) * 0.3;

	ALPHA = use_alpha_scissor ? tex.a * coverage : 1.0;
	ALPHA_SCISSOR_THRESHOLD = use_alpha_scissor ? alpha_cut : 0.0;
#endif
	ROUGHNESS = 0.88;
	SPECULAR = 0.05;

#ifdef SOOTY
	// A camada de fuligem só pintava a face da frente.
	float soot = FRONT_FACING ? soot_cover(soot_position) : 0.0;

	ALBEDO = mix(ALBEDO, soot_color, soot);
	ROUGHNESS = mix(ROUGHNESS, 1.0, soot);
	// O brilho do material cai com o quadrado deste número: a raiz o faz cair na medida da fuligem.
	SPECULAR *= sqrt(1.0 - soot);
#endif
}


void light() {
	// Luz macia que dá a volta na massa de folhas, e o sol que atravessa a copa contra a luz: o lado de
	// lá acende em verde-amarelo em vez de cair no escuro.
	// O piso é só do sol. Numa lâmpada ATTENUATION é também o alcance: com piso, a que está longe
	// demais acendia a copa, e só nos quadrados de 32 pontos da tela em que o motor a lista.
	float shade_light = LIGHT_IS_DIRECTIONAL ? mix(0.22, 1.0, ATTENUATION) : ATTENUATION;
	float shade_through = LIGHT_IS_DIRECTIONAL ? mix(0.35, 1.0, ATTENUATION) : ATTENUATION;
	float ndotl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndotl + 0.36) / 1.36, 0.0, 1.0);
	float lit = wrap * wrap * (3.0 - 2.0 * wrap) * shade_light;
	float back_sun = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.0);
	float edge_rim = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 1.7);
	float through = back_sun * (0.35 + 0.65 * edge_rim) + edge_rim * clamp(ndotl * 0.5 + 0.5, 0.0, 1.0) * 0.4;
	vec3 sun_warmth = mix(vec3(1.0), warm_sun_tint, lit);
	// Forward+ multiplica DIFFUSE_LIGHT pelo ALBEDO no fim. A resposta antiga
	// quadrava a cor da folha, acentuando o verde e o grão da textura. Na massa
	// usamos um ganho escalar calibrável, mantendo a resposta antiga no LOD,
	// de perto e nas luzes pontuais (onde não queremos reabrir o defeito noturno).
	float paint = LIGHT_IS_DIRECTIONAL ? crown_mass : 0.0;
	vec3 diffuse_response = mix(ALBEDO, vec3(crown_diffuse_gain), paint);
	vec3 direct = diffuse_response * sun_warmth * lit * 1.12;
	vec3 translucent = diffuse_response * backlight_tint * through * shade_through * translucency_strength;

	DIFFUSE_LIGHT += (direct + translucent) * LIGHT_COLOR / PI;
}
