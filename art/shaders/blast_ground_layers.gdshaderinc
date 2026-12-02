// Partes comuns do chão que a explosão deforma (BlastGround), para qualquer grama por baixo:
// a altura do vértice é a cratera (height_texture, uma amostra por vértice) somada ao relevo fixo
// (base_height_texture, grade grossa; preto = plano), e a cor passa de grama -> grama seca ->
// terra revolvida -> carvão pela máscara (R = queimado, G = brasa acesa).
// square_uv: 0..1 de um canto a outro do quadrado (o UV da malha plana).

uniform sampler2D height_texture : repeat_disable, filter_linear;
uniform sampler2D mask_texture : repeat_disable, filter_linear;
uniform sampler2D base_height_texture : repeat_disable, filter_linear, hint_default_black;
uniform sampler2D soil_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// Amostras por lado das texturas de cratera, da grade do relevo, e metros entre duas amostras.
uniform float sample_count = 193.0;
uniform float base_sample_count = 2.0;
uniform float meters_per_sample = 0.25;
uniform float soil_meters_per_tile = 3.0;
uniform vec3 dry_grass_color : source_color = vec3(0.62, 0.52, 0.2);
uniform vec3 soil_color : source_color = vec3(0.5, 0.33, 0.2);
uniform vec3 charcoal_color : source_color = vec3(0.05, 0.045, 0.05);
uniform vec3 ash_color : source_color = vec3(0.3, 0.29, 0.3);
uniform vec3 ember_color : source_color = vec3(1.0, 0.32, 0.04);
uniform float ember_energy = 1.2;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(12.9898, 78.233))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	vec2 smooth_local = local * local * (3.0 - 2.0 * local);
	float bottom = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), smooth_local.x);
	float top = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), smooth_local.x);
	return mix(bottom, top, smooth_local.y);
}

// Um texel por amostra: a amostra cai no centro do texel dela.
vec2 texel_uv(vec2 square_uv, float count) {
	return square_uv * (count - 1.0) / count + vec2(0.5 / count);
}

float surface_height(vec2 square_uv) {
	return textureLod(height_texture, texel_uv(square_uv, sample_count), 0.0).r
		+ textureLod(base_height_texture, texel_uv(square_uv, base_sample_count), 0.0).r;
}

vec3 surface_normal(vec2 square_uv) {
	vec2 step_x = vec2(1.0 / (sample_count - 1.0), 0.0);
	float slope_x = surface_height(square_uv - step_x) - surface_height(square_uv + step_x);
	float slope_z = surface_height(square_uv - step_x.yx) - surface_height(square_uv + step_x.yx);
	return normalize(vec3(slope_x, 2.0 * meters_per_sample, slope_z));
}

// A borda da mancha sai roída por ruído em vez de seguir o círculo do pincel.
float ragged_burn(float burn, vec2 position) {
	vec2 turned = vec2(position.x * 0.8 - position.y * 0.6, position.x * 0.6 + position.y * 0.8);
	float ragged = value_noise(turned * 0.9) * 0.6 + value_noise(position * 2.3 + 7.0) * 0.4 - 0.5;
	return clamp(burn + ragged * 0.42 * smoothstep(0.0, 0.12, burn), 0.0, 1.0);
}

// Cor do chão em position (metros no mundo) com a máscara por cima da grama; a brasa sai em
// emission.
vec3 burnt_ground(vec3 grass, vec2 position, vec2 mask, out vec3 emission) {
	emission = vec3(0.0);

	if (mask.r <= 0.001 && mask.g <= 0.001) {
		return grass;
	}

	float burn = ragged_burn(mask.r, position);
	vec3 color = mix(grass, dry_grass_color * (0.7 + grass.g * 0.8), smoothstep(0.04, 0.2, burn));

	if (burn > 0.24 || mask.g > 0.001) {
		float soil_grain = texture(soil_texture, position / soil_meters_per_tile).r;
		float clods = value_noise(position * 2.6);
		vec3 soil = soil_color * (0.55 + soil_grain * 0.5 + step(0.62, clods) * 0.12);

		color = mix(color, soil, smoothstep(0.24, 0.42, burn));

		if (burn > 0.62 || mask.g > 0.001) {
			float ash = step(0.7, value_noise(position * 7.0)) * 0.35;
			vec3 charcoal = mix(charcoal_color, ash_color, ash) * (0.7 + soil_grain * 0.5);

			color = mix(color, charcoal, max(smoothstep(0.62, 0.84, burn), mask.g * 0.7));
		}
	}

	if (mask.g > 0.001) {
		float flicker = 0.6 + 0.4 * value_noise(position * 3.0 + vec2(TIME * 1.7, -TIME * 1.1));
		float ember = mask.g * flicker * smoothstep(0.68, 0.84, value_noise(position * 9.0));

		emission = ember_color * ember * ember_energy;
	}

	return color;
}
