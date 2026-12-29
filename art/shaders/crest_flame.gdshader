shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// O penacho do cavaleiro renegado: poder vermelho que nasce no elmo e corre no formato da crina (dono, 22/12: "o
// cabelo também é poder saindo em formato desse cabelo, não é fixo"). Cada língua é uma fita presa aos ossos soltos da
// crina (tools_src/boss_knight_helm.py): UV = (lado, raiz à ponta), UV2 = (semente, largura em metros). Aqui ela vira
// de frente para a câmera, ondula, fica para trás do movimento e é roída por ruído que corre da raiz à ponta. Umas
// fazem o corpo, outras descolam do arco em labareda, e outras são soltas: um clarão que percorre a curva, sai dela e
// some.
// Soma e cobre ao mesmo tempo (premultiplicado): de dia não some contra o céu e de noite não estoura.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 core_color : source_color = vec3(1.0, 0.26, 0.13);
uniform vec3 arch_color : source_color = vec3(0.78, 0.05, 0.05);
uniform vec3 fall_color : source_color = vec3(0.5, 0.022, 0.09);
// O fundo entre as mechas.
uniform vec3 shade_color : source_color = vec3(0.17, 0.012, 0.03);
// Acima de 1 a curva de tons do jogo (branco em 1,8) chapava o vermelho e o penacho virava uma mancha.
uniform float energy = 0.95;
uniform float scroll_speed = 0.75;
uniform float wave_reach = 0.028;
uniform float release_rate = 0.8;
uniform float release_reach = 0.16;
// Quanto as labaredas descolam do arco, em metros na ponta.
uniform float peel_reach = 0.3;
uniform float opacity = 0.93;
// Quanto o ruído abre buracos no meio do arco, onde as línguas se empilham.
uniform float hollow = 0.9;
// As línguas abrem mais que a fita da malha: largas e macias parecem fogo, finas parecem pelo.
uniform float swell = 1.7;
// Os índices são os mesmos de blade_energy.gdshader: os dois materiais moram na mesma malha.
instance uniform float power : instance_index(0) = 0.5;
instance uniform float gone : instance_index(1) = 0.0;
// Para onde o poder vai além da curva, no espaço da malha e em metros na ponta (PowerWisps).
instance uniform vec3 drift : instance_index(2) = vec3(0.0);

varying float seed;
varying float is_loose;
varying float peel_start;
varying float cycle;
// Quanto da luz do salão pega ali: em cima clara, por baixo escura. É o que dá volume ao arco.
varying float lit;
// Fita vista de ponta não tem lado para mostrar: virava um toco de bordas retas.
varying float broadside;


void vertex() {
	float tip_share = UV.y;
	float reach = 0.6 + 0.4 * fract(UV2.x * 13.7);
	vec3 across = normalize(TANGENT);
	vec3 outward = normalize(NORMAL);
	vec3 along = cross(outward, across);

	seed = UV2.x;

	float kind = fract(seed * 7.13);

	is_loose = step(0.74, kind);
	// onde a labareda descola da curva; 2 = a língua é do corpo, não descola
	peel_start = kind > 0.42 && kind <= 0.74 ? 0.06 + 0.5 * fract(seed * 31.7) : 2.0;
	cycle = fract(TIME * release_rate * reach + seed * 5.31);
	VERTEX -= across * (UV.x - 0.5) * UV2.y;

	lit = smoothstep(-0.75, 0.95, normalize(outward + along * 0.25).y);

	float wave = sin(tip_share * 7.0 - TIME * 5.0 * reach + seed * TAU);
	wave += 0.5 * sin(tip_share * 16.0 - TIME * 9.0 * reach + seed * 40.0);

	VERTEX += (across + outward * 0.6) * wave * wave_reach * smoothstep(0.0, 0.5, tip_share) * (0.7 + 0.6 * power);
	VERTEX += drift * tip_share * tip_share * reach;

	float peel = max(tip_share - peel_start, 0.0);
	float flicker = 0.75 + 0.35 * sin(TIME * 3.7 * reach + seed * 50.0);

	VERTEX += (outward * peel_reach + drift * 0.8) * sqrt(peel) * peel * 4.0 * flicker;
	VERTEX += (outward * release_reach + drift * 0.5) * is_loose * cycle * cycle;

	vec3 camera_position = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 toward_camera = normalize(camera_position - VERTEX);
	vec3 side = cross(along, toward_camera);

	broadside = smoothstep(0.35, 0.85, length(side) / max(length(along), 0.001));
	VERTEX += side / max(length(side), 0.001) * (UV.x - 0.5) * UV2.y * swell;
	NORMAL = toward_camera;
}


void fragment() {
	float tip_share = UV.y;
	float run = TIME * scroll_speed * (0.7 + 0.6 * power);
	float coarse = texture(noise_texture, vec2(UV.x * 0.3 + seed * 3.7, tip_share * 1.5 - run * 1.3 + seed)).r;
	float fine = texture(noise_texture, vec2(UV.x * 0.65 + seed * 9.1, tip_share * 1.7 - run * 2.0)).r;
	float edge = 1.0 - abs((UV.x - 0.5) * 2.0 + (coarse - 0.5) * 0.9 * tip_share);
	float pulse = 0.5 + 0.5 * sin(tip_share * 11.0 - TIME * 6.0 + coarse * 5.0 + seed * 3.0);
	float heat = edge * 0.8 + 0.2 * power + 0.3 * pulse - 0.1;

	heat -= (coarse * 1.3 + fine * 1.2 - 0.95) * mix(0.9, 2.0, tip_share);
	heat -= smoothstep(0.08, 0.25, tip_share) * (1.0 - smoothstep(0.6, 0.85, tip_share)) * hollow * smoothstep(0.3, 0.7, fine);
	heat -= smoothstep(0.04, 0.27, tip_share - peel_start) * 1.5;
	heat -= smoothstep(0.5, 1.0, tip_share) * (0.75 - 0.3 * power);
	// as soltas: só o trecho por onde o clarão passa, que se apaga ao sair da ponta
	heat -= is_loose * (smoothstep(0.05, 0.3, abs(tip_share - mix(0.15, 1.05, cycle))) * 1.5 + smoothstep(0.65, 1.0, cycle));
	heat -= gone * 1.8;
	heat *= smoothstep(0.0, 0.05, tip_share) * broadside;

	float cover = smoothstep(0.03, 0.4, heat);
	float hot = clamp(heat, 0.0, 1.0);
	// Cada mecha tem o tom dela, escurece para a beira e deixa sombra na de trás: empilhadas, contam-se uma a uma.
	float strand = mix(0.3, 1.0, fract(seed * 17.31));
	float ridge = smoothstep(0.05, 0.85, edge);
	float vein = smoothstep(0.35, 0.75, fine) * ridge;
	float tone = mix(0.25, 1.0, lit) * strand * mix(0.25, 1.0, ridge) * mix(0.45, 1.0, hot);
	vec3 body = mix(arch_color, fall_color, smoothstep(0.4, 0.95, tip_share));
	vec3 color = mix(shade_color, body, smoothstep(0.08, 0.75, tone));

	// O calor só nas veias e no alto das mechas de cima.
	color = mix(color, core_color, smoothstep(0.42, 0.95, tone + vein * 0.35) * mix(0.75, 0.2, tip_share));
	ALBEDO = color * energy * (0.8 + 0.4 * power);
	// e não na conta da cor: assim a névoa também some onde não há poder (sobrava um halo claro de dia)
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = cover * opacity;
}
