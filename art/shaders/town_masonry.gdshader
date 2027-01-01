shader_type spatial;
render_mode cull_disabled;

// As paredes, os telhados e o calçamento da vila: o material padrão do motor (cor no UV, cor do
// vértice, relevo, brilho) com o tempo pintado por cima, na mesma mão da textura: manchas largas de
// tom (quebram a repetição do ladrilho), o pé do muro úmido e com limo, o que a chuva escorre da
// fachada, musgo no rejunte do calçamento e cada telha com o seu tom. TownWear troca o material na
// importação; uma leitura do ruído por escala, sem malha nem textura a mais.

uniform sampler2D albedo_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_texture : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness = 0.9;

// Quanto a mancha larga muda o tom.
uniform float tone_amount : hint_range(0.0, 1.0) = 0.6;
// O pé do muro: força e altura, em metros.
uniform float foot_amount : hint_range(0.0, 1.0) = 0.0;
uniform float foot_height = 1.1;
uniform float streak_amount : hint_range(0.0, 1.0) = 0.0;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.0;
// Quanto mais (ou menos) lugares o limo toma.
uniform float moss_reach : hint_range(-0.2, 0.2) = 0.0;
// O limo que sai do rejunte e toma a pedra toda (0 no calçamento, que é pisado e varrido).
uniform float moss_cover : hint_range(0.0, 1.0) = 1.0;
// Claro médio da textura: o limo guarda o claro e escuro da pedra de baixo.
uniform float mean_light = 0.5;
uniform vec3 moss_color : source_color = vec3(0.42, 0.52, 0.2);
uniform vec3 moss_shade_color : source_color = vec3(0.23, 0.34, 0.17);
// Onde o rejunte está na textura: de x (nada) a y (rejunte cheio), pelo claro e escuro dela ou, com
// joint_by_warmth, pelo quanto ela puxa para o marrom.
uniform vec2 joint_range = vec2(0.5, 0.36);
uniform bool joint_by_warmth = false;
// Telhas por volta da textura (0 = não é telhado) e onde começa a primeira fileira.
uniform vec2 tile_grid = vec2(0.0);
uniform float tile_start = 0.14;
uniform float tile_amount : hint_range(0.0, 1.0) = 0.0;

const float BROAD_SCALE = 0.045;
const float FINE_SCALE = 0.23;
const vec3 COOL_TONE = vec3(0.84, 0.9, 1.0);
const vec3 WARM_TONE = vec3(1.13, 1.05, 0.92);
const vec3 DAMP_TONE = vec3(0.6, 0.68, 0.66);

// Lugar do ponto para o ruído (com o canto da casa somado: duas casas iguais não se mancham igual),
// altura dele acima do pé do modelo e para onde a face olha.
varying vec3 wear_spot;
varying vec3 wear_facing;
varying float rise;


float hash_2d(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * 0.1031);

	mixed += dot(mixed, mixed.yzx + 33.33);

	return fract((mixed.x + mixed.y) * mixed.z);
}


void vertex() {
	vec2 corner = MODEL_MATRIX[3].xz;

	wear_spot = VERTEX + vec3(corner.x, 0.0, corner.y) * 1.37;
	wear_facing = NORMAL;
	rise = VERTEX.y;
}


void fragment() {
	vec3 painted = texture(albedo_texture, UV).rgb;
	vec3 facing = abs(wear_facing);
	bool is_flat = facing.y > 0.6;
	vec2 spot = is_flat ? wear_spot.xz : (facing.x > facing.z ? wear_spot.zy : wear_spot.xy);
	float side = 1.0 - smoothstep(0.35, 0.65, facing.y);
	float broad = texture(wear_noise, spot * BROAD_SCALE).r;
	float fine = texture(wear_noise, spot * FINE_SCALE + 0.37).r;
	// A mancha tem beira de pincel: larga no meio, roída pelo ruído miúdo.
	float patchy = smoothstep(0.4, 0.6, broad * 0.7 + fine * 0.3);
	vec3 color = painted * tint.rgb * COLOR.rgb;

	color *= mix(vec3(1.0), mix(COOL_TONE, WARM_TONE, patchy), tone_amount);

	if (tile_amount > 0.0) {
		vec2 tile = UV * tile_grid - vec2(0.0, tile_start * tile_grid.y);
		float seen = 1.0 - smoothstep(0.25, 0.7, max(fwidth(tile.x), fwidth(tile.y)));
		float own = hash_2d(floor(tile));

		// Quase todas parecidas; uma em cada seis, bem mais clara ou queimada.
		own = (own - 0.5) * (0.5 + step(0.84, fract(own * 7.0)));
		color *= mix(vec3(1.0), vec3(1.0 + own, 1.0 + own * 0.8, 1.0 + own * 0.6), tile_amount * seen);
	}

	float light = dot(painted, vec3(0.3, 0.5, 0.2));
	float warmth = (painted.r - painted.b) / max(painted.r, 0.001);
	float joint = clamp(
			((joint_by_warmth ? warmth : light) - joint_range.x) / (joint_range.y - joint_range.x), 0.0, 1.0);
	float foot = side * (1.0 - smoothstep(foot_height * (0.15 + 0.5 * fine), foot_height * (0.5 + fine), rise));
	float streak = texture(wear_noise, spot * vec2(0.5, 0.03)).r;

	streak = smoothstep(0.52, 0.72, streak) * side * streak_amount;
	color *= mix(vec3(1.0), DAMP_TONE, max(foot * foot_amount, streak * 0.35));

	// O limo sai do rejunte e só cobre a pedra onde a mancha é forte; no muro, só no pé
	// e, pouco, nos beirais.
	float reach = fine * 0.65 + broad * 0.35 + moss_reach;

	if (foot_amount > 0.0) {
		reach += foot * foot_amount * 0.12 - (1.0 - foot) * mix(0.1, 0.6, side);
	}

	float moss = smoothstep(0.52, 0.6, reach) * joint;

	moss = max(moss, smoothstep(0.66, 0.72, reach + joint * 0.03) * moss_cover) * moss_amount;
	color = mix(color, mix(moss_shade_color, moss_color, fine) * clamp(0.4 + 0.6 * light / mean_light, 0.4, 1.2), moss);

	ALBEDO = color;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	ROUGHNESS = mix(texture(roughness_texture, UV).g * roughness, 1.0, moss);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
