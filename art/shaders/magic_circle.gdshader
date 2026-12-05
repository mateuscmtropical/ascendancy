shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// O círculo no chão puxado para a câmera (metros, ao longo do raio de visão, sem mudar de tamanho na
// tela): no relevo torto ele não some embaixo da terra.
uniform float ground_bias = 0.6;
// Uma camada de círculo mágico (art/vfx/circles/*.png, de tools_src/build_magic_circles.py): faixa de
// runas, figura ou selo do meio (um canal da máscara cada, instance layer), cada uma girando no seu
// ritmo pelo TIME (segurar a carga cheia não congela nada). Traço quente quase branco, halo
// carmesim tirado de um mip borrado da mesma máscara, cor HDR para o glow estourar.
// progress revela em varredura: a faixa de fora primeiro, depois a figura, por último o selo, com
// a borda da varredura mais acesa. charge aviva o brilho; flare (clarão do disparo) leva tudo ao
// branco. beacon acende mais o círculo do céu. Mistura com alfa (não soma), para aparecer também
// contra o céu claro.

uniform sampler2D mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec3 halo_color : source_color = vec3(0.62, 0.0, 0.035);
uniform vec3 line_color : source_color = vec3(1.0, 0.02, 0.1);
uniform vec3 hot_color : source_color = vec3(1.0, 0.5, 0.55);
uniform float energy = 2.6;
uniform float halo_strength = 0.9;
// Com beacon cheio: brilho a mais, halo a mais e opacidade do véu de dentro do disco.
uniform float beacon_glow : hint_range(0.0, 4.0) = 1.6;
uniform float beacon_halo : hint_range(0.0, 2.0) = 0.8;
uniform float beacon_veil : hint_range(0.0, 1.0) = 0.22;
// Voltas por segundo de cada camada (o sinal é o sentido).
uniform float runes_spin = 0.05;
uniform float figure_spin = -0.09;
uniform float seal_spin = 0.16;
instance uniform float progress = 1.0;
instance uniform float fade = 1.0;
instance uniform float charge = 1.0;
instance uniform float flare = 0.0;
// 0 a 1: o círculo do céu acende mais com a carga (mais brilho, halo mais cheio e um véu carmesim
// por dentro), para ler de longe contra o céu tingido.
instance uniform float beacon = 0.0;
// Fase e sentido próprios de cada círculo da pilha (sentido = sinal).
instance uniform float phase = 0.0;
instance uniform float direction = 1.0;
// Qual camada este plano desenha: 0 runas, 1 figura, 2 selo (cada uma num plano, em alturas um
// pouco diferentes, para o círculo ter relevo).
instance uniform float layer = 0.0;

vec2 turned(vec2 uv, float turns) {
	float angle = TAU * turns;
	vec2 point = uv - 0.5;
	return vec2(
		point.x * cos(angle) - point.y * sin(angle), point.x * sin(angle) + point.y * cos(angle)
	) + 0.5;
}

// Quanto da camada já foi desenhado: varre do ângulo 0 até share, com a borda acesa. A frente da
// varredura passa do fim da volta (SWEEP_SOFT a mais): com share 1 a ponta macia ficava no fecho da
// volta e deixava uma linha apagada no círculo cheio, como uma emenda.
const float SWEEP_SOFT = 0.02;

vec2 sweep(vec2 uv, float share) {
	float angle = fract(atan(uv.y - 0.5, uv.x - 0.5) / TAU + 0.25);
	float front = share * (1.0 + SWEEP_SOFT);
	float drawn = 1.0 - smoothstep(front - SWEEP_SOFT, front, angle);
	float edge = (1.0 - smoothstep(0.0, 0.05, abs(angle - front))) * step(front, 1.0);
	return vec2(drawn, edge);
}

vec2 layer_of(int channel, vec2 uv, float turns, float share) {
	vec2 spun = turned(uv, turns);
	vec2 drawn = sweep(uv, clamp(share, 0.0, 1.0));
	float line = texture(mask, spun)[channel];
	float halo = textureLod(mask, spun, 4.5)[channel] * 2.4;
	return vec2(line, halo) * drawn.x + vec2(drawn.y * halo * 0.8, drawn.y * 0.25);
}

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float pulled = min(view.z + ground_bias, -0.05);

	view.xyz *= pulled / min(view.z, -0.05);
	POSITION = PROJECTION_MATRIX * view;
}


void fragment() {
	float time = TIME * direction;
	float flicker = 0.88 + 0.12 * sin(TIME * 21.0 + phase * 7.0) * sin(TIME * 13.0 + phase);
	vec2 ink;

	if (layer < 0.5) {
		ink = layer_of(0, UV, phase + time * runes_spin, progress * 1.6);
	} else if (layer < 1.5) {
		ink = layer_of(1, UV, -phase + time * figure_spin, progress * 1.6 - 0.35);
	} else {
		ink = layer_of(2, UV, phase * 2.0 + time * seal_spin, progress * 1.6 - 0.6);
	}

	float line = clamp(ink.x, 0.0, 1.0);
	float halo = clamp(ink.y, 0.0, 1.5) * halo_strength * (1.0 + beacon * beacon_halo);
	float heat = mix(0.55, 1.0, charge) * flicker * (1.0 + beacon * beacon_glow);
	float radius = length(UV - 0.5);
	// Fora do disco nada: o clamp da textura esticaria a borda até os cantos do plano.
	float disc = 1.0 - smoothstep(0.49, 0.5, radius);
	// Véu só na camada de baixo (runas), para as três não somarem.
	float veil = beacon * beacon_veil * smoothstep(0.5, 0.2, radius) * step(layer, 0.5);
	vec3 ink_color = mix(line_color, hot_color, line * line * 0.35) * line * 1.6;
	vec3 color = halo_color * (halo + veil) + ink_color;

	color = mix(color, hot_color * (line + halo), flare);
	ALBEDO = color * energy * heat * (1.0 + flare * 2.0);
	ALPHA = clamp(line + halo * 0.55 + veil, 0.0, 1.0) * fade * disc;
}
