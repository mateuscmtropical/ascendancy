shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Fitas espirais que a bola de fogo suga enquanto carrega (FireballSwirl): cada braço da malha é uma
// espiral num plano inclinado, de fora (UV.y = 0) até quase o miolo (UV.y = 1). NORMAL = direção da
// curva, UV.x = lado, UV2 = (sorteio do braço, largura). Aqui a fita abre de frente para a câmera,
// o vórtice gira em volta do Y e traços de energia correm pela fita para dentro. A carga acende
// mais braços, aquece a cor e o script acelera as fases (somadas por quadro, para não saltar quando
// a velocidade muda).

uniform sampler2D fire_ramp : source_color, repeat_disable;
uniform float energy = 2.2;
// Traços por braço e a parte do traço que é cauda (o resto é a cabeça que corre para dentro).
uniform float dash_count = 2.0;
uniform float tail_share = 0.75;

instance uniform float charge = 0.0;
instance uniform float flow_phase = 0.0;
instance uniform float spin_phase = 0.0;
// Igual ao da bola (fireball_orb.gdshader): positivo amarelo, negativo vermelho.
instance uniform float heat_shift = 0.0;
// Raio da bola em relação ao do vórtice: a fita some ao entrar nela.
instance uniform float core_share = 0.1;
// Apaga o vórtice inteiro por igual (o do estouro some aos poucos, sem fita sumindo de vez).
instance uniform float opacity = 1.0;
instance uniform float blue_heat = 0.0;

varying float seed;
varying float radius_share;


// The fire past the classic full charge (Fireball.blue_heat_for): the same flame at the hotter end,
// violet on the way and blue-white at the top.
vec3 bluer(vec3 flame, float share) {
	float light = clamp(dot(flame, vec3(0.35, 0.5, 0.15)), 0.0, 1.0);
	vec3 blue = mix(mix(vec3(0.03, 0.05, 0.5), vec3(0.12, 0.4, 1.0), smoothstep(0.0, 0.45, light)),
			vec3(0.85, 0.95, 1.0), smoothstep(0.45, 0.85, light));

	return mix(flame, blue, share);
}


mat3 spin_around_up(float angle) {
	float cosine = cos(angle);
	float sine = sin(angle);

	return mat3(vec3(cosine, 0.0, -sine), vec3(0.0, 1.0, 0.0), vec3(sine, 0.0, cosine));
}


void vertex() {
	mat3 spin = spin_around_up(spin_phase);
	vec3 curve_direction = normalize(spin * NORMAL);
	vec3 center = spin * VERTEX;
	vec3 camera_position = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 toward_camera = normalize(camera_position - center);
	vec3 side = normalize(cross(curve_direction, toward_camera));
	float along = UV.y;
	float width = UV2.y * (0.35 + 0.65 * sin(PI * along));

	seed = UV2.x;
	radius_share = length(center);
	VERTEX = center + side * width * (UV.x - 0.5);
	NORMAL = toward_camera;
}


void fragment() {
	float along = UV.y;
	float dash = fract(along * dash_count * (0.75 + seed * 0.5) - flow_phase + seed * 7.0);
	float head = smoothstep(0.0, tail_share, dash) * (1.0 - smoothstep(0.88, 1.0, dash));
	float across = smoothstep(0.0, 0.7, 1.0 - abs(UV.x - 0.5) * 2.0);
	float density = mix(0.3, 1.05, charge);
	float shown = smoothstep(seed - 0.2, seed, density);
	float fade_in = smoothstep(0.0, 0.3, along);
	float fade_core = smoothstep(core_share * 0.9, core_share * 1.5 + 0.03, radius_share);
	float intensity = head * head * across * shown * fade_in * fade_core;
	float ramp_point = mix(0.35, 1.0, head * along) + heat_shift * 0.7;
	vec3 color = texture(fire_ramp, vec2(clamp(ramp_point, 0.12, 1.0), 0.5)).rgb;

	ALBEDO = bluer(color, blue_heat) * energy * mix(0.6, 1.2, charge);
	ALPHA = clamp(intensity, 0.0, 1.0) * opacity;
}
