// Dobra uma malha reta pelo caminho do dragão (DragonPath), no vértice. Serve tanto para um modelo
// INTEIRO deitado ao longo de Z (focinho em z = 0, corpo para -Z, costas para +Y) quanto para peças:
// - UV2.x de cada vértice é a distância dele ao focinho (metros). No tronco é a do próprio vértice
//   (= -z, e a malha dobra); numa parte rígida (cabeça, perna) todos levam a da raiz dela e o que
//   sobra em z fica reto.
// - piece_start soma nessa distância: a mesma malha de tronco se repete (uma instância por trecho,
//   cada uma com o seu piece_start) entre as pernas da frente e as de trás.
// - A mandíbula gira em volta de jaw_hinge antes de a cabeça ir para o caminho: é o que tem o
//   vermelho da cor do vértice em 0 (malha sem cor é branca: nada dela é mandíbula).

uniform sampler2D path_texture : filter_nearest, repeat_disable, hint_default_black;
uniform float path_step = 0.5;
uniform float path_length = 158.0;
// Onde o focinho está (DragonClock.head_distance).
uniform float head_distance = 0.0;
// Até quantos metros do focinho o corpo já se desfez.
uniform float burnt_distance = -100.0;
instance uniform float piece_start = 0.0;
// Boca: 0 fechada, 1 escancarada (DragonClock.mouth_open), quantos radianos a mandíbula desce nela e
// a dobradiça (y altura, z para trás do focinho, no modelo reto; o eixo é o x).
uniform float mouth_open : hint_range(0.0, 1.0) = 0.0;
uniform float jaw_angle = 0.95;
uniform vec2 jaw_hinge = vec2(0.0, -6.0);

// Os bigodes (sway 1) balançam numa onda que corre da raiz, perto do focinho, para a ponta.
instance uniform float sway = 0.0;
uniform float sway_root = 1.8;
uniform float sway_metres = 0.28;

const int PATH_PLACE = 0;
const int PATH_FORWARD = 1;
const int PATH_UP = 2;


vec3 path_read(int row, float metres) {
	int last = textureSize(path_texture, 0).x - 1;
	float slot = clamp(metres / path_step, 0.0, float(last));
	int index = min(int(slot), max(last - 1, 0));
	vec3 here = texelFetch(path_texture, ivec2(index, row), 0).xyz;
	vec3 next = texelFetch(path_texture, ivec2(min(index + 1, last), row), 0).xyz;

	return mix(here, next, slot - float(index));
}


// A mandíbula desce: gira em volta da dobradiça, pelo peso dela neste vértice.
void open_jaw(float weight, inout vec3 place, inout vec3 normal, inout vec3 tangent) {
	float angle = mouth_open * jaw_angle * weight;
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));

	place.yz = turn * (place.yz - jaw_hinge) + jaw_hinge;
	normal.yz = turn * normal.yz;
	tangent.yz = turn * tangent.yz;
}


void sway_whiskers(inout vec3 place) {
	float out_along = max(abs(place.x) - sway_root, 0.0);
	float wave = TIME * 9.0 - out_along * 1.1;

	place.y += sin(wave) * out_along * sway_metres * sway;
	place.z += cos(wave) * out_along * sway_metres * 0.6 * sway;
}


// O que ainda não saiu do portal fica encolhido no meio dele; o que passou do chão segue reto.
void bend_along_path(float from_snout, inout vec3 place, inout vec3 normal, inout vec3 tangent) {
	float metres = head_distance - from_snout;
	vec3 forward = normalize(path_read(PATH_FORWARD, metres) + vec3(0.0, 0.0, 1e-6));
	vec3 up = normalize(path_read(PATH_UP, metres) + vec3(0.0, 1e-6, 0.0));
	mat3 frame = mat3(cross(up, forward), up, forward);
	vec3 centre = path_read(PATH_PLACE, metres) + forward * max(metres - path_length, 0.0);
	// O que a malha tem de z além do lugar dela no corpo (zero no tronco).
	vec3 around = vec3(place.xy, place.z + from_snout - piece_start);

	place = centre + frame * around * step(0.0, metres);
	normal = frame * normal;
	tangent = frame * tangent;
}


float ember_hash(vec3 cell) {
	return fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}


float ember_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 blend = smoothstep(0.0, 1.0, fract(point));
	vec2 side = vec2(0.0, 1.0);
	vec4 near = vec4(ember_hash(cell + side.xxx), ember_hash(cell + side.yxx),
			ember_hash(cell + side.xyx), ember_hash(cell + side.yyx));
	vec4 far = vec4(ember_hash(cell + side.xxy), ember_hash(cell + side.yxy),
			ember_hash(cell + side.xyy), ember_hash(cell + side.yyy));
	vec4 deep = mix(near, far, blend.z);
	vec2 high = mix(deep.xy, deep.zw, blend.y);

	return mix(high.x, high.y, blend.x);
}


// Metros que faltam para este ponto se desfazer (negativo: já se desfez), com a frente rasgada.
float metres_to_burn(float from_snout, vec3 place) {
	return from_snout - burnt_distance + (ember_noise(place * 0.9) - 0.5) * 9.0;
}
