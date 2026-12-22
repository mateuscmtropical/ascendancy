shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// O penacho do cavaleiro renegado: poder vermelho que nasce no elmo e corre no formato da crina (dono, 22/12: "o
// cabelo também é poder saindo em formato desse cabelo, não é fixo"). Cada língua é uma fita presa aos ossos soltos da
// crina (tools_src/boss_knight_helm.py): UV = (lado, raiz à ponta), UV2 = (semente, largura em metros). Aqui ela vira
// de frente para a câmera, ondula, fica para trás do movimento e é roída por ruído que corre da raiz à ponta. Uma em
// cada três é solta: um clarão que percorre a curva, sai dela e some.
// Soma e cobre ao mesmo tempo (premultiplicado): de dia não some contra o céu e de noite não estoura.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 core_color : source_color = vec3(1.0, 0.45, 0.2);
uniform vec3 arch_color : source_color = vec3(1.0, 0.13, 0.1);
uniform vec3 fall_color : source_color = vec3(0.5, 0.06, 0.24);
uniform float energy = 1.25;
uniform float scroll_speed = 0.75;
uniform float wave_reach = 0.022;
uniform float release_rate = 0.8;
uniform float release_reach = 0.09;
uniform float opacity = 0.8;
// Os índices são os mesmos de blade_energy.gdshader: os dois materiais moram na mesma malha.
instance uniform float power : instance_index(0) = 0.5;
instance uniform float gone : instance_index(1) = 0.0;
// Para onde o poder vai além da curva, no espaço da malha e em metros na ponta (PowerWisps).
instance uniform vec3 drift : instance_index(2) = vec3(0.0);

varying float seed;
varying float is_loose;
varying float cycle;


void vertex() {
	float tip_share = UV.y;
	float reach = 0.6 + 0.4 * fract(UV2.x * 13.7);
	vec3 across = normalize(TANGENT);
	vec3 outward = normalize(NORMAL);
	vec3 along = cross(outward, across);

	seed = UV2.x;
	is_loose = step(0.66, fract(seed * 7.13));
	cycle = fract(TIME * release_rate * reach + seed * 5.31);
	VERTEX -= across * (UV.x - 0.5) * UV2.y;

	float wave = sin(tip_share * 7.0 - TIME * 5.0 * reach + seed * TAU);
	wave += 0.5 * sin(tip_share * 16.0 - TIME * 9.0 * reach + seed * 40.0);

	VERTEX += (across + outward * 0.6) * wave * wave_reach * tip_share * (0.7 + 0.6 * power);
	VERTEX += drift * tip_share * tip_share * reach;
	VERTEX += (outward * release_reach + drift * 0.5) * is_loose * cycle * cycle;

	vec3 camera_position = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 toward_camera = normalize(camera_position - VERTEX);
	vec3 side = cross(along, toward_camera);

	VERTEX += side / max(length(side), 0.001) * (UV.x - 0.5) * UV2.y;
	NORMAL = toward_camera;
}


void fragment() {
	float tip_share = UV.y;
	float run = TIME * scroll_speed * (0.7 + 0.6 * power);
	float coarse = texture(noise_texture, vec2(UV.x * 0.5 + seed * 3.7, tip_share * 0.9 - run + seed)).r;
	float fine = texture(noise_texture, vec2(UV.x * 1.7 + seed * 9.1, tip_share * 0.7 - run * 1.6)).r;
	float edge = 1.0 - abs((UV.x - 0.5) * 2.0 + (coarse - 0.5) * 0.9 * tip_share);
	float pulse = 0.5 + 0.5 * sin(tip_share * 10.0 - TIME * 5.5 + coarse * 4.0);
	float heat = edge * 0.95 + 0.2 * power + 0.12 * pulse;

	heat -= (coarse * 0.9 + fine * 0.9 - 0.7) * mix(0.6, 1.7, tip_share);
	heat -= smoothstep(0.5, 1.0, tip_share) * (0.75 - 0.3 * power);
	// as soltas: só o trecho por onde o clarão passa, que se apaga ao sair da ponta
	heat -= is_loose * (smoothstep(0.05, 0.3, abs(tip_share - mix(0.15, 1.05, cycle))) * 1.5 + smoothstep(0.65, 1.0, cycle));
	heat -= gone * 1.8;
	heat *= smoothstep(0.0, 0.05, tip_share);

	float cover = smoothstep(0.04, 0.4, heat);
	float hot = clamp(heat, 0.0, 1.0);
	vec3 color = mix(arch_color, fall_color, smoothstep(0.4, 0.95, tip_share)) * mix(0.3, 1.0, hot);

	color = mix(color, core_color, hot * hot * hot * mix(0.75, 0.15, tip_share));
	ALBEDO = color * energy * (0.8 + 0.4 * power) * cover;
	ALPHA = cover * opacity;
}
