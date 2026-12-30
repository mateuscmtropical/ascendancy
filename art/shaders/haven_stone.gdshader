shader_type spatial;

// A pedra e o reboco de Glasshaven: o material padrão do motor (cor, relevo, cor do vértice,
// textura pelos três lados do modelo) com o tempo por cima, no espaço do mundo: limo nas faces de
// cima e no pé dos muros, sujeira que escorre e se junta em manchas. Tudo por conta, sem textura a
// mais. Com moss_amount e dirt_amount em 0 (o padrão) a pedra fica limpa, como era.

// Trechos do caminho (começo e fim de cada um): é deles que sai a altura do pé dos muros.
const int MAX_STRETCHES = 16;

uniform sampler2D albedo_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap;
// Só o canal vermelho; branco (o padrão) é a pedra toda fosca.
uniform sampler2D roughness_texture : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float normal_depth = 0.4;
uniform float specular = 0.25;
uniform vec3 texture_scale = vec3(0.22);

uniform float moss_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 moss_color : source_color = vec3(0.38, 0.43, 0.21);
uniform vec3 moss_shade_color : source_color = vec3(0.24, 0.31, 0.18);
uniform vec3 dirt_color : source_color = vec3(0.3, 0.24, 0.18);
// Até que altura do pé do muro o limo e a sujeira sobem, em metros.
uniform float moss_height = 2.4;
uniform float dirt_height = 1.1;

// Pontos do mundo, dois por trecho (Glasshaven preenche). Sem trecho nenhum, só há limo em cima.
uniform vec3 stretches[2 * MAX_STRETCHES];
uniform int stretch_count = 0;
// Mais longe do caminho que isto (os outros quarteirões), o pé do muro não se sabe: sem limo nele.
uniform float stretch_reach = 22.0;

varying vec3 triplanar_weights;
varying vec3 triplanar_position;
varying vec3 world_position;
varying vec3 world_normal;
varying float foot;


vec3 triplanar_texture(sampler2D image, vec3 weights, vec3 position) {
	vec3 sampled = texture(image, position.xy).rgb * weights.z;

	sampled += texture(image, position.xz).rgb * weights.y;
	sampled += texture(image, position.zy * vec2(-1.0, 1.0)).rgb * weights.x;

	return sampled;
}


// A altura do caminho no ponto dele mais perto daqui.
float foot_near(vec2 here) {
	float nearest = 1e9;
	float height = -1e4;

	for (int index = 0; index < stretch_count; index++) {
		vec3 start = stretches[index * 2];
		vec3 way = stretches[index * 2 + 1] - start;
		float along = clamp(dot(here - start.xz, way.xz) / max(dot(way.xz, way.xz), 1e-4), 0.0, 1.0);
		vec3 spot = start + way * along;
		float away = distance(here, spot.xz);

		height = away < nearest ? spot.y : height;
		nearest = min(nearest, away);
	}

	return nearest < stretch_reach ? height : -1e4;
}


float grid_hash(vec3 cell) {
	cell = fract(cell * 0.1031);
	cell += dot(cell, cell.zyx + 31.32);

	return fract((cell.x + cell.y) * cell.z);
}


float value_noise(vec3 position) {
	vec3 cell = floor(position);
	vec3 share = fract(position);

	share = share * share * (3.0 - 2.0 * share);

	vec4 low = vec4(
			grid_hash(cell),
			grid_hash(cell + vec3(1.0, 0.0, 0.0)),
			grid_hash(cell + vec3(0.0, 1.0, 0.0)),
			grid_hash(cell + vec3(1.0, 1.0, 0.0)));
	vec4 high = vec4(
			grid_hash(cell + vec3(0.0, 0.0, 1.0)),
			grid_hash(cell + vec3(1.0, 0.0, 1.0)),
			grid_hash(cell + vec3(0.0, 1.0, 1.0)),
			grid_hash(cell + vec3(1.0, 1.0, 1.0)));
	vec4 deep = mix(low, high, share.z);
	vec2 row = mix(deep.xz, deep.yw, share.x);

	return mix(row.x, row.y, share.y);
}


void vertex() {
	vec3 facing = abs(NORMAL);

	TANGENT = normalize(vec3(0.0, 0.0, -1.0) * facing.x + vec3(1.0, 0.0, 0.0) * (facing.y + facing.z));
	BINORMAL = normalize(vec3(0.0, 1.0, 0.0) * (facing.x + facing.z) + vec3(0.0, 0.0, -1.0) * facing.y);
	triplanar_weights = facing / max(facing.x + facing.y + facing.z, 1e-5);
	triplanar_position = VERTEX * texture_scale * vec3(1.0, -1.0, 1.0);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	foot = foot_near(world_position.xz);
}


void fragment() {
	vec3 texel = triplanar_texture(albedo_texture, triplanar_weights, triplanar_position);
	float up = normalize(world_normal).y;
	float side = 1.0 - smoothstep(0.35, 0.7, abs(up));
	float rise = world_position.y - foot;
	// Manchas largas, com a beira roída por um ruído miúdo e pelo claro e escuro da pedra.
	float broad = value_noise(world_position * 0.42);
	float fine = value_noise(world_position * 2.7);
	float grain = dot(texel, vec3(0.33)) - 0.5;
	float patchy = broad * 0.66 + fine * 0.34 - grain * 0.25;
	// O que escorre: ruído esticado na altura.
	float streak = value_noise(world_position * vec3(2.3, 0.22, 2.3));
	float low = 1.0 - smoothstep(0.0, moss_height, rise);
	float on_top = smoothstep(0.55, 0.9, up);
	float moss = smoothstep(0.62, 0.78, patchy + 0.3 * low * side + 0.16 * on_top);
	float dirt = (1.0 - smoothstep(0.0, dirt_height * (0.5 + broad), rise)) * 0.6;

	dirt = max(dirt, smoothstep(0.56, 0.86, streak + 0.12 * (broad - 0.5)) * 0.75) * side;
	texel *= COLOR.rgb;
	texel = mix(texel, texel * dirt_color * 2.0, dirt * dirt_amount);
	// O limo guarda o claro e escuro da pedra de baixo.
	texel = mix(
			texel,
			mix(moss_shade_color, moss_color, fine) * (0.55 + 0.9 * dot(texel, vec3(0.33))),
			moss * moss_amount * step(-0.5, up));

	ALBEDO = texel;
	NORMAL_MAP = triplanar_texture(normal_texture, triplanar_weights, triplanar_position);
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = triplanar_texture(roughness_texture, triplanar_weights, triplanar_position).r;
	SPECULAR = specular;
	METALLIC = 0.0;
}
