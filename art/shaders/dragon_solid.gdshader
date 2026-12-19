shader_type spatial;
render_mode cull_disabled;

#include "dragon_path.gdshaderinc"

// Corpo do dragão da magia: a textura de dragon.glb (ouro, barriga em placas, crista), dobrada pelo
// caminho, com as faixas de luz do jogo, um contorno aceso e a brasa comendo do focinho ao rabo.

// No corpo a imagem se repete ao longo dele (v).
uniform sampler2D skin_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float paint_depth = 1.5;
uniform float glow_energy = 0.06;
uniform vec3 rim_color : source_color = vec3(1.0, 0.8, 0.35);
uniform float rim_energy = 0.35;
uniform vec3 ember_color : source_color = vec3(1.0, 0.42, 0.08);
uniform float ember_energy = 7.0;
uniform float ember_metres = 3.0;
// Os bigodes (sway 1) balançam numa onda que corre da raiz, perto do focinho, para a ponta.
instance uniform float sway = 0.0;
uniform float sway_root = 1.8;
uniform float sway_metres = 0.28;

// Aqui z é a distância ao focinho.
varying vec3 body_place;


float soft_bands(float lit) {
	return smoothstep(0.3, 0.42, lit) * 0.55 + smoothstep(0.6, 0.74, lit) * 0.45;
}


void sway_whiskers(inout vec3 place) {
	float out_along = max(abs(place.x) - sway_root, 0.0);
	float wave = TIME * 9.0 - out_along * 1.1;

	place.y += sin(wave) * out_along * sway_metres * sway;
	place.z += cos(wave) * out_along * sway_metres * 0.6 * sway;
}


void vertex() {
	body_place = vec3(VERTEX.xy, piece_start - VERTEX.z);
	sway_whiskers(VERTEX);
	open_jaw(1.0 - COLOR.r, VERTEX, NORMAL, TANGENT);
	bend_along_path(UV2.x + piece_start, VERTEX, NORMAL, TANGENT);
}


void fragment() {
	float left = metres_to_burn(body_place.z, body_place);
	float ember = 1.0 - smoothstep(0.0, ember_metres, left);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 paint = texture(skin_texture, UV).rgb;

	if (left < 0.0) {
		discard;
	}

	// Mais funda que a da imagem: ao sol do jogo o ouro claro lavava e a cara perdia o desenho.
	ALBEDO = pow(paint, vec3(paint_depth));
	NORMAL_MAP = texture(skin_normal, UV).rgb;
	ROUGHNESS = 0.5;
	EMISSION = paint * glow_energy + rim_color * rim * rim_energy * 0.5
			+ ember_color * ember * ember_energy;
}


void light() {
	float lit = dot(NORMAL, LIGHT) * 0.5 + 0.5;

	DIFFUSE_LIGHT += soft_bands(lit) * ATTENUATION * LIGHT_COLOR / PI;
}
