shader_type spatial;
render_mode cull_disabled;

// Os objetos das ruas de trás de Glasshaven, cada um numa superfície só: a cor vem do vértice e o
// alfa diz de que é feito aquele pedaço (KINDS em tools_src/haven_mesh.py). Assim um barril com aros
// de ferro, uma lanterna e a roupa do varal saem num desenho só, por mais cópias que haja.

const int WOOD = 0;
const int FABRIC = 1;
const int WARE = 2;
const int IRON = 3;
const int STONE = 4;
const int LEAF = 5;
const int LANTERN = 6;
const int EMBER = 7;
const float LAST_KIND = 7.0;

global uniform float night_glow;

uniform sampler2D wood_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D skin_normal : hint_normal, repeat_enable, filter_linear_mipmap;
// A cor do vértice é a da madeira: da textura ficam o veio e um pouco do tom.
uniform vec3 wood_mean = vec3(0.26, 0.115, 0.036);
uniform float wood_grain : hint_range(0.0, 1.0) = 0.8;
uniform vec3 candle_color : source_color = vec3(1.0, 0.72, 0.38);
uniform float candle_energy = 3.0;
uniform vec3 ember_color : source_color = vec3(1.0, 0.36, 0.08);
uniform float ember_energy = 2.4;
// Balanço da roupa no varal, em metros na barra.
uniform float sway = 0.035;
// Quanto cada cópia muda de tom: a roupa pendurada troca de cor, o resto só clareia ou escurece.
uniform float dye_turn = 2.4;
uniform float tone_spread : hint_range(0.0, 0.5) = 0.13;

varying flat int kind;
varying float dyed;
varying flat float lot;


// Um número de 0 a 1 para cada cópia, tirado de onde ela está.
float lot_of(vec3 spot) {
	return fract(sin(dot(floor(spot.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
}


void vertex() {
	kind = int(round(COLOR.a * LAST_KIND));
	lot = lot_of(MODEL_MATRIX[3].xyz);
	// Só o pano alto (varal, armação do tintureiro): o gato e o saco ficam da cor deles.
	dyed = kind == FABRIC ? smoothstep(1.15, 1.35, VERTEX.y) : 0.0;

	if (kind == FABRIC) {
		vec3 here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// Só o que está no alto e solto: o pano de cima da corda e o do chão ficam parados.
		float loose = smoothstep(0.9, 1.5, VERTEX.y) * (1.0 - abs(NORMAL.y));

		VERTEX += NORMAL * sway * loose * sin(TIME * 1.3 + here.x * 0.9 + here.z * 0.7 + VERTEX.y * 1.4);
	}
}


// A cor girada em volta do cinza: o claro continua claro e o branco continua branco.
vec3 turned(vec3 color, float angle) {
	vec3 axis = vec3(0.57735);

	return (
		color * cos(angle)
		+ cross(axis, color) * sin(angle)
		+ axis * dot(axis, color) * (1.0 - cos(angle))
	);
}


// O relevo na face, sem tangente na malha: a base sai de como o UV corre na tela.
vec3 bumped(vec3 normal, vec3 view_position, vec2 uv, vec3 texel, float depth) {
	vec3 across = dFdx(view_position);
	vec3 down = dFdy(view_position);
	vec2 uv_across = dFdx(uv);
	vec2 uv_down = dFdy(uv);
	vec3 down_side = cross(down, normal);
	vec3 across_side = cross(normal, across);
	vec3 tangent = down_side * uv_across.x + across_side * uv_down.x;
	vec3 bitangent = down_side * uv_across.y + across_side * uv_down.y;
	float longest = max(dot(tangent, tangent), dot(bitangent, bitangent));
	vec2 bump = (texel.xy * 2.0 - 1.0) * depth;

	if (longest < 1e-12) {
		return normal;
	}

	return normalize(normal + (tangent * bump.x - bitangent * bump.y) / sqrt(longest));
}


void fragment() {
	vec3 grain = texture(wood_albedo, UV).rgb;
	vec3 veins = texture(wood_normal, UV).rgb;
	vec3 threads = texture(weave_normal, UV * 5.0).rgb;
	vec3 dents = texture(skin_normal, UV * 2.6).rgb;
	vec3 color = COLOR.rgb;

	color = max(turned(color, (lot - 0.5) * dye_turn * dyed), vec3(0.0));
	color *= 1.0 + (lot - 0.5) * 2.0 * tone_spread * (1.0 - dyed);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;

	if (kind == WOOD) {
		vec3 tone = grain / wood_mean;
		float light = dot(tone, vec3(0.333));

		color *= mix(vec3(1.0), mix(vec3(light), tone, 0.3), wood_grain);
		NORMAL = bumped(NORMAL, VERTEX, UV, veins, 0.8);
	} else if (kind == FABRIC) {
		NORMAL = bumped(NORMAL, VERTEX, UV, threads, 0.7);
		ROUGHNESS = 1.0;
		BACKLIGHT = color * 0.28;
	} else if (kind == WARE) {
		NORMAL = bumped(NORMAL, VERTEX, UV, dents, 0.6);
		ROUGHNESS = 0.72;
		SPECULAR = 0.4;
	} else if (kind == IRON) {
		NORMAL = bumped(NORMAL, VERTEX, UV, dents, 0.5);
		ROUGHNESS = 0.5;
		METALLIC = 0.6;
	} else if (kind == STONE) {
		NORMAL = bumped(NORMAL, VERTEX, UV * 0.5, dents, 1.0);
	} else if (kind == LEAF) {
		ROUGHNESS = 1.0;
		BACKLIGHT = vec3(0.12, 0.16, 0.05);
	} else if (kind == LANTERN) {
		float flicker = 0.88 + 0.12 * sin(TIME * 2.3 + NODE_POSITION_WORLD.x);

		color = vec3(0.42, 0.36, 0.24);
		ROUGHNESS = 0.12;
		EMISSION = candle_color * candle_energy * night_glow * flicker;
	} else {
		EMISSION = color * ember_color * ember_energy * (0.8 + 0.2 * sin(TIME * 3.1 + UV.x * 9.0));
	}

	ALBEDO = clamp(color, 0.0, 1.0);
}
