shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_lambert, specular_disabled;
// Nuvem de cogumelo (chapéu, tronco e saia de poeira, cada um numa malha): a superfície incha em
// novelos por um ruído 3D que corre para fora pela normal (a nuvem parece rolar e ferver). Por
// heat (1 recém explodida, 0 fria): fogo branco-amarelo vira laranja e se esconde nas dobras e
// embaixo, a fumaça fica escura por cima. dissolve (0 a 1) come a nuvem em buracos até sumir.
// Opaca (com discard), para receber luz e sombra do mundo como uma nuvem de verdade.

uniform vec3 smoke_color : source_color = vec3(0.3, 0.27, 0.25);
uniform vec3 soot_color : source_color = vec3(0.09, 0.08, 0.08);
uniform vec3 fire_color : source_color = vec3(1.0, 0.28, 0.04);
uniform vec3 hot_color : source_color = vec3(1.0, 0.86, 0.55);
uniform float fire_energy = 9.0;
uniform float swell = 0.22;
uniform float noise_scale = 2.4;
uniform float boil_speed = 0.35;
instance uniform float heat = 1.0;
instance uniform float dissolve = 0.0;
instance uniform float seed = 0.0;

varying float billow;
varying vec3 local;

float hash(vec3 point) {
	point = fract(point * 0.3183099 + 0.1);
	point *= 17.0;
	return fract(point.x * point.y * point.z * (point.x + point.y + point.z));
}

float noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 along = fract(point);
	vec3 blend = along * along * (3.0 - 2.0 * along);

	return mix(
		mix(
			mix(hash(cell), hash(cell + vec3(1, 0, 0)), blend.x),
			mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), blend.x),
			blend.y
		),
		mix(
			mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), blend.x),
			mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), blend.x),
			blend.y
		),
		blend.z
	);
}

float fbm(vec3 point) {
	return noise(point) * 0.55 + noise(point * 2.1 + 7.3) * 0.3 + noise(point * 4.3 + 3.1) * 0.15;
}

void vertex() {
	vec3 boil = NORMAL * TIME * boil_speed;

	billow = fbm(VERTEX * noise_scale - boil + seed);
	local = VERTEX;
	VERTEX += NORMAL * (billow - 0.35) * swell;
}

void fragment() {
	float detail = noise(local * noise_scale * 3.2 - vec3(0.0, TIME * 0.3, 0.0) + seed);
	float fold = clamp(billow * 0.75 + detail * 0.35, 0.0, 1.0);
	float below = clamp(0.5 - local.y * 0.5, 0.0, 1.0);
	float fire = clamp(heat * 1.8 - fold * 1.1 + below * 0.5 * heat - (1.0 - heat) * 0.6, 0.0, 1.0);

	if (detail * 0.5 + fold * 0.5 < dissolve * 1.1 - 0.05) {
		discard;
	}

	ALBEDO = mix(soot_color, smoke_color, fold) * mix(0.6, 1.0, clamp(local.y * 0.5 + 0.5, 0.0, 1.0));
	ROUGHNESS = 1.0;
	EMISSION = mix(fire_color, hot_color, heat * heat * (1.0 - fold * 0.6)) * fire * fire * fire_energy;
}
