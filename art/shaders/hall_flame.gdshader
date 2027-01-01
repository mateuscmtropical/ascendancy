shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;

// O fogo dos braseiros, das tochas e da fogueira dos salões (HallFlames). Cada língua é um cartão de pé, que só gira em
// volta do eixo dele para olhar a câmera: larga no pé, puxada para cima e roída por ruído que corre do pé à ponta. Ela
// cobre e soma ao mesmo tempo (premultiplicado): só somada, sobre a parede azulada, a chama ficava rosa. O último cartão
// de cada fogo são as fagulhas.
//
// INSTANCE_CUSTOM: semente, para que lado do fogo a língua nasce (x e z, em larguras da boca) e 1 se for o de fagulhas.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D heat_ramp : repeat_disable, source_color;
uniform vec3 spark_color : source_color = vec3(1.0, 0.42, 0.08);
uniform float spark_energy = 3.5;
// A chama só some colada na lente (metros dela): de invisível a inteira.
uniform vec2 near_fade = vec2(0.3, 1.0);
// Largura e altura do cartão no tamanho 1 (HallFlames.CARD).
uniform vec2 card = vec2(1.8, 1.1);

varying flat float seed;
varying flat float is_spark;
// Quanto a língua está para a direita do fogo, vista daqui.
varying flat float lean;
// O cartão em metros.
varying flat vec2 reach;


void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - foot));
	float pulse;

	seed = INSTANCE_CUSTOM.x;
	is_spark = INSTANCE_CUSTOM.w;
	lean = dot(vec3(INSTANCE_CUSTOM.y, 0.0, INSTANCE_CUSTOM.z), side);
	pulse = 0.5 + 0.5 * sin(TIME * (2.3 + seed * 1.9) + seed * 30.0);
	reach = card * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	reach.y *= mix(0.84 + 0.3 * pulse, 1.0, is_spark);
	VERTEX = foot + side * (UV.x - 0.5) * reach.x + vec3(0.0, (1.0 - UV.y) * reach.y, 0.0);
}


float draw(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}


// Quanto a língua cobre ali e o calor dela.
vec2 tongue(float across, float rise, float time) {
	float run = time * (0.8 + 0.4 * seed);
	float coarse = texture(noise_texture, vec2(across * 0.17 + seed * 3.7, rise * 0.42 - run * 0.55 + seed * 5.1)).r;
	float fine = texture(noise_texture, vec2(across * 0.36 + seed * 7.9, rise * 0.85 - run * 1.15 + seed)).r;
	float sway = (coarse - 0.5) * 1.15 * rise + sin(rise * 5.0 - time * 4.2 + seed * 40.0) * 0.12 * rise + lean * 0.55 * rise * rise;
	float wide = pow(1.0 - rise, 0.78) * (0.66 + 0.42 * sin(min(rise * 4.2, PI * 0.5)));
	float inside = 1.0 - abs(across * 1.8 - sway) / max(wide, 0.02);

	inside -= (fine * 1.25 + coarse * 0.55 - 0.7) * (0.24 + 1.9 * rise);

	float cover = smoothstep(0.0, 0.16, inside) * smoothstep(0.0, 0.06, rise);

	return vec2(cover, clamp(inside * 0.78 + (1.0 - rise) * 0.16 - 0.06, 0.0, 1.0));
}


// Uma fagulha por casa de uma grade que sobe, e nem toda casa tem a dela.
float sparks(float across, float rise, float time) {
	vec2 grid = vec2(across * 2.6 + sin(rise * 6.0 + time * 1.1) * 0.35, rise * 6.0 - time * 0.95 + seed * 17.0);
	vec2 cell = floor(grid);
	float one = draw(cell);
	float two = fract(one * 57.3);
	vec2 away = (fract(grid) - 0.2 - 0.6 * vec2(two, fract(one * 113.7))) * reach / vec2(5.2, 6.0);
	float lit = smoothstep(1.0, 0.3, length(away * vec2(1.0, 0.62)) / (0.006 + 0.009 * two));

	return lit * step(0.55, one) * smoothstep(0.95, 0.25, rise) * smoothstep(0.02, 0.15, rise);
}


void fragment() {
	float across = UV.x * 2.0 - 1.0;
	float rise = 1.0 - UV.y;
	float near = smoothstep(near_fade.x, near_fade.y, -VERTEX.z);
	float time = TIME + seed * 20.0;

	if (is_spark > 0.5) {
		float spark = sparks(across, rise, time) * near;

		ALBEDO = spark_color * spark_energy;
		PREMUL_ALPHA_FACTOR = spark;
		ALPHA = 0.0;
	} else {
		vec2 fire = tongue(across, rise, time);

		ALBEDO = texture(heat_ramp, vec2(fire.y, 0.5)).rgb * (0.9 + 0.75 * fire.y);
		PREMUL_ALPHA_FACTOR = fire.x * near;
		ALPHA = fire.x * (0.62 + 0.33 * fire.y) * near;
	}
}
