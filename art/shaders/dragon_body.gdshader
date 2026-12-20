shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;

#include "dragon_path.gdshaderinc"

// O dragão da magia é energia, não bicho: ouro translúcido (o mundo aparece tingido por dentro dele),
// contorno em brasa e escamas, rosto e dentes desenhados em linhas de luz que correm da cabeça ao
// rabo. A imagem é dado, não cor (tools_src/dragon_light.py): vermelho = linha de luz, verde = calor
// por dentro, azul = ponto em branco (olhos, dentes). O dragão sólido é dragon_solid.gdshader.
// Ele é a luz da cena: as linhas e o miolo passam do limiar do halo (glow) mesmo com o céu fechado.
// O fundo vem da tela já pintada: assim só aparece a frente do corpo, em qualquer ordem de desenho.

uniform sampler2D light_texture : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 glass_color : source_color = vec3(1.0, 0.66, 0.2);
uniform float glass_share = 0.7;
uniform float bend_of_light = 0.02;
uniform vec3 deep_color : source_color = vec3(1.0, 0.4, 0.01);
uniform vec3 hot_color : source_color = vec3(1.0, 0.78, 0.22);
uniform float heat_energy = 1.2;
uniform vec3 line_color : source_color = vec3(1.0, 0.88, 0.5);
uniform float line_energy = 2.3;
uniform vec3 rim_color : source_color = vec3(1.0, 0.72, 0.2);
uniform float rim_energy = 4.5;
uniform float spark_energy = 4.0;
uniform vec3 ember_color : source_color = vec3(1.0, 0.6, 0.2);
uniform float ember_energy = 7.0;
uniform float ember_metres = 3.0;
// As pontas (crista, juba, tufo do rabo) tremulam como chama: metros e voltas por segundo.
uniform float flicker_metres = 0.7;
uniform float flicker_speed = 7.0;

// Aqui z é a distância ao focinho.
varying vec3 body_place;


void vertex() {
	float flame = 1.0 - COLOR.g;
	float wave = TIME * flicker_speed - VERTEX.z * 0.8 + VERTEX.x * 0.6;

	body_place = vec3(VERTEX.xy, piece_start - VERTEX.z);
	VERTEX += vec3(sin(wave), cos(wave * 0.7) * 0.5, sin(wave * 0.6)) * flame * flicker_metres;
	sway_whiskers(VERTEX);
	open_jaw(1.0 - COLOR.r, VERTEX, NORMAL, TANGENT);
	bend_along_path(UV2.x + piece_start, VERTEX, NORMAL, TANGENT);
}


void fragment() {
	float left = metres_to_burn(body_place.z, body_place);
	float ember = 1.0 - smoothstep(0.0, ember_metres, left);
	// Na curva fechada a normal dobrada erra e virava contorno no meio do corpo: vale a face também.
	vec3 face = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	float edge = 1.0 - clamp(max(dot(NORMAL, VIEW), abs(dot(face, VIEW))), 0.0, 1.0);
	float rim = edge * edge * edge;
	vec3 data = texture(light_texture, UV).rgb;
	// Pulsos de luz que correm da cabeça ao rabo, sobre uma fervura mais lenta.
	float pulse = pow(0.5 + 0.5 * sin(body_place.z * 0.32 - TIME * 9.0), 4.0);
	float boil = ember_noise(vec3(body_place.xy * 0.5, body_place.z * 0.3 - TIME * 3.0));
	float heat = 0.2 + data.g * (0.45 + 0.8 * boil);
	vec3 behind = textureLod(screen_texture, SCREEN_UV - NORMAL.xy * bend_of_light, 0.0).rgb;

	if (left < 0.0) {
		discard;
	}

	ALBEDO = behind * glass_color * glass_share * (1.0 - 0.6 * heat)
			+ mix(deep_color, hot_color, heat) * heat * heat_energy
			+ line_color * data.r * line_energy * (0.45 + 0.4 * boil + 0.9 * pulse)
			+ rim_color * rim * rim_energy
			+ vec3(1.0, 0.95, 0.8) * data.b * spark_energy
			+ ember_color * ember * ember_energy;
}
