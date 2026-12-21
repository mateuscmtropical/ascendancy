shader_type spatial;

// Rocha das masmorras cavadas no morro (art/dungeons/*_shell.glb), sem UV: a textura vem em três planos
// pela posição no mundo, e a cor pelas camadas da rocha (arenito em leitos horizontais, xisto em lâminas
// inclinadas), cada leito com o seu tom. Musgo no que olha para cima e nas manchas úmidas; no chão, areia
// ou lama. COLOR.r = quanto o canto é aberto (o Blender mede): escurece fendas e cantos.

uniform sampler2D grain_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color_a : source_color = vec3(0.72, 0.6, 0.5);
uniform vec3 color_b : source_color = vec3(0.6, 0.47, 0.38);
uniform vec3 color_c : source_color = vec3(0.8, 0.72, 0.6);
// Veios de outra cor (o ferro do xisto): força e cor.
uniform vec3 vein_color : source_color = vec3(0.7, 0.36, 0.14);
uniform float vein_amount = 0.0;
uniform vec3 layer_axis = vec3(0.0, 1.0, 0.0);
uniform float layer_spacing = 1.2;
uniform vec3 moss_color : source_color = vec3(0.26, 0.36, 0.12);
uniform float moss_amount = 0.5;
// O chão: 1 é chão (areia, lama), 0 é parede.
uniform float floor_mode = 0.0;
uniform vec3 floor_color : source_color = vec3(0.7, 0.58, 0.46);
uniform float grain_scale = 0.35;
uniform float roughness = 0.9;
uniform float specular = 0.3;

varying vec3 world_point;
varying vec3 world_normal;


float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}


vec4 triplanar(sampler2D source, vec3 point, vec3 weights) {
	return texture(source, point.zy) * weights.x + texture(source, point.xz) * weights.y + texture(source, point.xy) * weights.z;
}


void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}


void fragment() {
	vec3 facing = normalize(world_normal);
	vec3 weights = pow(abs(facing), vec3(4.0));
	weights /= weights.x + weights.y + weights.z;
	float grain = triplanar(grain_texture, world_point * grain_scale, weights).r;
	float detail = triplanar(detail_texture, world_point * 0.11, weights).r;
	float fine = triplanar(detail_texture, world_point * 0.9, weights).r;
	float layer = dot(world_point, normalize(layer_axis)) / layer_spacing + (detail - 0.5) * 0.9;
	float bed = floor(layer);
	float within = fract(layer);
	vec3 rock = mix(color_a, color_b, hash(bed));
	rock = mix(rock, color_c, step(0.72, hash(bed + 17.0)));
	// A junta entre dois leitos é uma linha funda e escura.
	rock *= 0.62 + 0.38 * smoothstep(0.0, 0.12, within) * smoothstep(1.0, 0.86, within);
	rock *= 0.78 + 0.44 * grain;
	rock *= 0.85 + 0.3 * fine;
	float vein = smoothstep(0.62, 0.9, detail + hash(bed + 5.0) * 0.4 - 0.25) * vein_amount;
	rock = mix(rock, vein_color * (0.8 + 0.4 * fine), vein);
	float upward = clamp(facing.y, 0.0, 1.0);
	float moss = smoothstep(0.45, 0.8, upward * 0.9 + detail * 0.6 + (fine - 0.5) * 0.4 - 0.25) * moss_amount;
	moss = max(moss, smoothstep(0.62, 0.8, detail + fine * 0.3) * moss_amount * 0.55);
	vec3 ground = floor_color * (0.75 + 0.35 * detail) * (0.9 + 0.2 * fine);
	vec3 color = mix(rock, moss_color * (0.6 + 0.6 * fine), moss * (1.0 - floor_mode));
	color = mix(color, ground, floor_mode * smoothstep(0.55, 0.85, upward));
	float open_corner = COLOR.r;

	ALBEDO = color * (0.55 + 0.45 * open_corner);
	AO = open_corner;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(roughness, 0.95, moss);
	SPECULAR = specular;
}
