shader_type spatial;

#include "res://art/shaders/wilds_ground_color.gdshaderinc"

// Pele de rocha das cavernas (tools_src/cave_mesh.py): as mesmas lascas dos paredões de fora, úmidas em
// manchas, e chão de terra pisada com pedrinhas. Cor do vértice: r = o quanto o ponto é aberto (0 nas
// frestas), g = quanto é chão, b = quão fundo ele fica da boca (0 na boca, 1 lá dentro).

uniform vec3 wall_tint : source_color = vec3(0.72, 0.7, 0.7);
uniform vec3 moss_tint : source_color = vec3(0.24, 0.34, 0.16);
uniform vec3 floor_dark_color : source_color = vec3(0.2, 0.16, 0.12);
uniform vec3 floor_light_color : source_color = vec3(0.46, 0.38, 0.28);
uniform float damp : hint_range(0.0, 1.0) = 0.4;
// Geada: branca no chão, no alto das saliências e nas frestas.
uniform float frost : hint_range(0.0, 1.0) = 0.0;
// Visto de fora, o fundo da caverna é escuro (a câmera lá dentro põe 0).
uniform float outside_dark : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_position;
varying vec3 world_normal;
// Quanto acima do chão da boca.
varying float above_door;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	above_door = VERTEX.y;
}


void fragment() {
	float camera_distance = length(world_position - CAMERA_POSITION_WORLD);
	vec3 up = normalize(world_normal);
	bool is_roof = abs(up.y) > 0.8;
	vec3 lean;
	// No teto e no chão as lascas são lidas de cima.
	vec3 wall = is_roof
			? cliff_color(vec3(world_position.x, world_position.z, 0.0), vec3(0.0, 0.2, 1.0), vec3(0.0, 0.0, 1.0), moss_tint, camera_distance, lean)
			: cliff_color(world_position, up, up, moss_tint, camera_distance, lean);
	vec4 detail = texture(ground_detail, world_position.xz * detail_scale);
	float patches = texture(detail_noise, world_position.xz * 0.031).r;
	float wet = smoothstep(0.62 - 0.3 * damp, 0.8 - 0.3 * damp, texture(detail_noise, world_position.xz * 0.05 + world_position.y * 0.03).r) * damp;
	float floor_share = smoothstep(0.35, 0.75, COLOR.g + (patches - 0.5) * 0.5);
	vec3 dirt = mix(floor_dark_color, floor_light_color, clamp(detail.g * 0.7 + patches * 0.45, 0.0, 1.0));
	float stone = smoothstep(0.54, 0.6, detail.b);

	if (is_roof) {
		lean = vec3(lean.x, 0.0, lean.y);
	}

	dirt = mix(dirt, wall * (0.7 + 0.4 * detail.b), stone);

	// De fora, a boca é do mesmo morro que a cerca: a cor e a umidade lá de dentro só entram com a fundura.
	float is_outer = outside_dark * (1.0 - smoothstep(0.02, 0.35, COLOR.b));

	wet *= 1.0 - 0.8 * is_outer;

	// Em cima da boca nasce relva, como no alto dos paredões; na soleira a terra é a do caminho.
	vec3 turf = mix(grass_root_color, meadow_reference_color, clamp(detail.g * 0.6 + patches * 0.25, 0.0, 1.0));

	// Rala nas beiras, com a pedra aparecendo entre os tufos.
	turf = mix(wall * 0.75, turf, smoothstep(0.3, 0.62, floor_share * 0.7 + detail.g * 0.45));

	vec3 road = mix(road_shadow_color, road_light_color, clamp(detail.g * 0.75 + patches * 0.35 - 0.05, 0.0, 1.0));

	road = mix(road, pebble_color * detail.b, smoothstep(0.56, 0.6, detail.b));
	dirt = mix(dirt, mix(road, turf, smoothstep(1.6, 3.2, above_door)), is_outer);

	vec3 color = mix(wall * mix(wall_tint, vec3(1.0), is_outer), dirt, floor_share);

	float rime = smoothstep(0.35, 0.8, patches * 0.6 + detail.g * 0.5 + max(up.y, 0.0) * 0.25 - 0.35 * stone) * frost;

	color = mix(color, vec3(0.74, 0.82, 0.92) * (0.75 + 0.35 * detail.b), rime * mix(0.45, 0.8, floor_share));
	color *= mix(0.3, 1.0, COLOR.r) * mix(1.0, 0.62, wet);
	color *= 1.0 - 0.9 * COLOR.b * outside_dark;
	ALBEDO = color;
	AO = mix(0.35, 1.0, COLOR.r) * (1.0 - 0.8 * COLOR.b * outside_dark);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + lean * (1.0 - floor_share)), 0.0)).xyz);
	ROUGHNESS = mix(0.95, 0.3, wet);
	SPECULAR = mix(0.15, 0.4, wet);
	// Lá dentro o molhado não espelha o céu.
	RADIANCE = vec4(mix(vec3(0.05), vec3(0.4), outside_dark), COLOR.b * (1.0 - outside_dark));
}
