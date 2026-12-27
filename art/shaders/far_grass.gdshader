shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;

// Capim de longe (WildsFarGrass): cada lâmina é um triângulo virado para a câmera, com pelo menos
// alguns pixels de largura, então longe ela engorda em vez de cintilar. O pé assenta na altura do
// chão do pedaço; perto a cor é a da grama de perto (grass_blades.gdshader) e, com a distância, vira
// a do chão pintado embaixo dela: no fim do alcance a lâmina some sem deixar borda.

#include "res://art/shaders/wilds_ground_color.gdshaderinc"
#include "res://art/shaders/blast_wind.gdshaderinc"
#include "res://art/shaders/grass_cuts.gdshaderinc"

const float CHUNK_SIZE = 64.0;
const float CHUNK_CELLS = 32.0;
// Largura da lâmina por metro de distância (uns 3 pixels em 1080p) e a menor dela (m).
const float WIDTH_PER_METER = 0.0034;
const float LEAST_WIDTH = 0.16;

// Canto do pedaço no mundo (x e z). NODE_POSITION_WORLD não serve: no MultiMesh é o do canteiro.
uniform vec2 chunk_corner;
// Por vértice do pedaço: altura, quanto ela sobe para o leste e para o sul e quanto o chão é areia de
// margem (WildsFarGrass.prepare).
uniform sampler2D chunk_relief : repeat_disable, filter_linear;
// Cor do chão por vértice (relva do bioma).
uniform sampler2D chunk_colors : repeat_disable, filter_linear;
// Campos de flores: vermelho = WildsFlowerFields.FieldKind (papoula, centáurea, violeta, misto), verde =
// que parte das lâminas é flor. As cores são as de grass_blades.gdshader.
uniform sampler2D flower_fields : repeat_disable, filter_linear;
const float FIELD_CELLS = 16.0;
const vec3 DAISY = vec3(1.0, 0.93, 0.75);
const vec3 FIELD_COLORS[4] = { vec3(0.91, 0.017, 0.009), vec3(0.015, 0.047, 0.79), vec3(0.233, 0.073, 0.79), vec3(0.91, 0.017, 0.009) };
const float DAISY_SHARE = 0.018;
uniform float blade_height = 0.85;
// Na lavoura (crop_share) a lâmina é alta e da cor do chão dela, da raiz escura à espiga clara.
const float WHEAT_HEIGHT = 1.5;
// Distância em que a cor da grama de perto vira a do chão pintado.
uniform vec2 blend_to_ground = vec2(14.0, 60.0);
// Só a silhueta de capim na faixa onde ainda há tufos de perto recebe a
// penumbra da raiz; flores/lavoura e a cor final do chão ficam intactas.
uniform float painted_blade_strength : hint_range(0.0, 1.0) = 0.9;
// Pegada da vila (x mínimo, z mínimo, x máximo, z máximo): só os built_rect_count primeiros valem.
uniform vec4 built_rects[4];
uniform int built_rect_count = 0;
// Chão de cratera sobre este pedaço: x e z mínimos e o lado, com o estrago dele.
uniform bool has_crater = false;
uniform vec3 crater_rect = vec3(0.0, 0.0, 1.0);
uniform sampler2D height_texture : repeat_disable, filter_linear;
uniform sampler2D mask_texture : repeat_disable, filter_linear;
// Bits dos queimados que tocam este pedaço (WildsFarGrass).
uniform ivec2 cut_mask = ivec2(65535, 65535);
// Distância em que a faixa nasce (x a y) e some (z a w).
instance uniform vec4 shown_from_to = vec4(26.0, 44.0, 140.0, 190.0);

varying vec3 blade_color;
varying float shade;
// A normal do chão debaixo da lâmina: com a do plano, o capim acendia na ladeira escura do sol baixo.
varying vec3 ground_up;


// in_chunk: posição em células do pedaço (0 a CHUNK_CELLS).
vec2 sample_uv(vec2 in_chunk) {
	return (in_chunk + 0.5) / (CHUNK_CELLS + 1.0);
}


// 1 no chão que aceita capim, 0 na vila, na estrada, na margem e na rocha das ladeiras.
// relief: chunk_relief.
float growth_at(vec2 world_xz, vec4 relief) {
	float flatness = normalize(vec3(-relief.g, 2.0 * CHUNK_SIZE / CHUNK_CELLS, -relief.b)).y;
	float growth = smoothstep(0.78, 0.84, flatness) * (1.0 - smoothstep(0.15, 0.3, relief.a));

	growth *= smoothstep(0.2, 1.6, road_at(world_xz).r);

	for (int index = 0; index < built_rect_count; index++) {
		vec4 rect = built_rects[index];
		bool is_inside = all(greaterThan(world_xz, rect.xy)) && all(lessThan(world_xz, rect.zw));

		growth = is_inside ? 0.0 : growth;
	}

	return growth;
}


// Cor da flor da lâmina em rgb e, em a, 1 se ela é flor. draw: dois sorteios da lâmina.
vec4 flower_at(vec2 in_chunk, vec2 draw) {
	vec2 cell = in_chunk / CHUNK_CELLS * FIELD_CELLS;
	float share = textureLod(flower_fields, (cell + 0.5) / (FIELD_CELLS + 1.0), 0.0).g;
	int kind = int(round(texelFetch(flower_fields, ivec2(round(cell)), 0).r * 255.0));
	float roll = fract(draw.x * 7.31 + draw.y * 3.77);
	vec3 color = FIELD_COLORS[clamp(kind, 0, 3)];

	// Prado misto: papoula, centáurea e margarida na mesma mancha.
	if (kind == 3 && draw.x > 0.42) {
		color = draw.x < 0.8 ? FIELD_COLORS[1] : DAISY;
	}

	color = roll < share ? color : DAISY;

	return vec4(color, step(roll, share) + step(1.0 - DAISY_SHARE, roll));
}


void vertex() {
	vec3 foot = VERTEX;
	vec2 in_chunk = (foot.xz - chunk_corner) / CHUNK_SIZE * CHUNK_CELLS;

	vec4 relief = textureLod(chunk_relief, sample_uv(in_chunk), 0.0);

	foot.y = relief.r;

	float camera_distance = length(foot - CAMERA_POSITION_WORLD);
	float shown = smoothstep(shown_from_to.x, shown_from_to.y, camera_distance)
			* (1.0 - smoothstep(shown_from_to.z, shown_from_to.w, camera_distance));

	blade_color = vec3(0.0);
	shade = 1.0;
	ground_up = normalize(vec3(-relief.g, 2.0 * CHUNK_SIZE / CHUNK_CELLS, -relief.b));
	NORMAL = ground_up;
	// Fora da faixa os três vértices ficam no mesmo ponto: nada é desenhado.
	VERTEX = foot;

	if (shown > 0.0) {
		shown *= growth_at(foot.xz, relief);
	}

	if (shown > 0.0) {
		vec3 ground_color = textureLod(chunk_colors, sample_uv(in_chunk), 0.0).rgb;
		vec2 in_crater = (foot.xz - crater_rect.xy) / crater_rect.z;
		bool is_on_crater = has_crater && all(greaterThanEqual(in_crater, vec2(0.0)))
				&& all(lessThanEqual(in_crater, vec2(1.0)));

		if (is_on_crater) {
			float samples = float(textureSize(height_texture, 0).x);
			vec2 crater_uv = (in_crater * (samples - 1.0) + 0.5) / samples;

			foot.y += textureLod(height_texture, crater_uv, 0.0).r;
			shown *= 1.0 - smoothstep(0.12, 0.3, textureLod(mask_texture, crater_uv, 0.0).r);
		}

		// O rastro da bola de fogo some daqui também (perto some a grama de perto, WildsGrass).
		if (cut_count > 0) {
			uint chunk_cut_mask = unpack_cut_mask(cut_mask);

			if (chunk_cut_mask != 0u) {
				shown *= 1.0 - cut_share_masked(foot.xz, chunk_cut_mask).y;
			}
		}

		vec4 flower = flower_at(in_chunk, COLOR.rg);
		// A flor é a mesma lâmina de ponta-cabeça, curta, no alto do capim e com a cor dela.
		float rise = mix(UV.y, 1.0 - UV.y, flower.a);
		vec2 wind = normalize(grass_streak_direction);
		vec2 to_camera = CAMERA_POSITION_WORLD.xz - foot.xz;
		vec2 aside = normalize(vec2(to_camera.y, -to_camera.x) + vec2(0.001));
		float width = max(LEAST_WIDTH, camera_distance * WIDTH_PER_METER) * shown;
		vec3 biome_color = sunlit_biome(ground_color);
		float wheat = crop_share(biome_color);
		float height = blade_height * mix(0.65 + COLOR.r * 0.6, WHEAT_HEIGHT, wheat) * shown;
		float gust = textureLod(detail_noise, foot.xz * 0.004 - wind * TIME * 0.006, 0.0).r;
		vec2 blast = blast_push(foot.xz);
		vec2 lean = (wind * gust * 0.3 + (COLOR.rg - 0.5) * 0.5 + blast) * height * rise;

		height *= 1.0 - 0.5 * length(blast);

		VERTEX = foot + vec3(lean.x, height * mix(rise, 0.65 + 0.35 * rise, flower.a), lean.y);
		VERTEX.xz += aside * (UV.x - 0.5) * width;

		vec3 biome_tint = clamp(biome_color / max(meadow_reference_color, vec3(0.01)), vec3(0.25), vec3(2.2));
		vec3 tip_color = mix(grass_tip_color, grass_sun_tip_color, COLOR.g * 0.4);
		vec3 near_color = mix(grass_root_color, tip_color, rise) * biome_tint;
		vec3 ground = wilds_meadow_color(foot.xz, biome_color, camera_distance);
		float wave = smoothstep(0.45, 0.75, gust);

		near_color = mix(near_color, biome_color * (0.45 + 0.75 * rise) * (1.0 + 0.3 * wave * rise), wheat);
		float ground_share = 0.72 + 0.24 * smoothstep(blend_to_ground.x, blend_to_ground.y, camera_distance);

		blade_color = mix(near_color, ground * mix(0.95, 1.07, rise), ground_share);
		flower.a *= 1.0 - 0.8 * wheat;
		blade_color = mix(blade_color, flower.rgb, flower.a * rise * (1.0 - 0.5 * ground_share));
		shade = mix(mix(0.72, 1.0, rise), 1.0, ground_share);
		float paint = painted_blade_strength * (1.0 - smoothstep(18.0, 44.0, camera_distance))
				* (1.0 - wheat) * (1.0 - clamp(flower.a, 0.0, 1.0));
		vec3 anchored = mix(vec3(0.67, 0.76, 0.93), vec3(1.0), smoothstep(0.03, 0.68, rise));
		blade_color *= mix(vec3(1.0), anchored, paint);
		shade = mix(shade, mix(0.76, 1.0, rise), paint * 0.7);
		blade_color = alpine_shade(blade_color, foot.y, camera_distance);
		blade_color *= cloud_shade(foot.xz);
		blade_color = apply_distant_haze(blade_color, foot, camera_distance);
	}
}


void fragment() {
	// A lâmina recebe a luz como o chão dela, dos dois lados.
	NORMAL = normalize((VIEW_MATRIX * vec4(ground_up, 0.0)).xyz);
	ALBEDO = blade_color;
	ROUGHNESS = 1.0;
	AO = shade;
	AO_LIGHT_AFFECT = 0.6;
}
