shader_type canvas_item;
render_mode unshaded;
// Cor da cena com a magia de explosão (SpellGrade): um passe só, uma amostra da tela. Na carga a
// cena perde o verde e escurece para magenta; no estouro vira laranja quente. Cada etapa mistura a
// cor da cena com a luminância dela vezes um tom (o tom passa de 1 para clarear no estouro),
// guardando um pouco da cor original. Os valores vêm de SpellGrade, que faz a mesma conta em
// grade_color (testada sem tela).

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float charge_amount : hint_range(0.0, 1.0) = 0.0;
uniform float blast_amount : hint_range(0.0, 1.0) = 0.0;
uniform float charge_keep : hint_range(0.0, 1.0) = 0.25;
uniform vec3 charge_tint = vec3(0.934, 0.189, 0.293);
uniform float blast_keep : hint_range(0.0, 1.0) = 0.2;
uniform vec3 blast_tint = vec3(1.795, 1.094, 0.586);
// Realces recebem menos tinta: a bola de fogo e o brilho dos círculos continuam se destacando.
uniform float highlight_from : hint_range(0.0, 1.0) = 0.8;
uniform float highlight_keep : hint_range(0.0, 1.0) = 0.7;
// Cor quente saturada (vermelho menos azul) recebe menos tinta: o fogo fica vivo.
uniform float warm_from : hint_range(0.0, 1.0) = 0.35;
uniform float warm_to : hint_range(0.0, 1.0) = 0.7;
uniform float warm_keep : hint_range(0.0, 1.0) = 0.8;

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

vec3 tinted(vec3 scene, vec3 tint, float keep, float amount) {
	float luminance = dot(scene, LUMA);
	vec3 target = mix(tint * luminance, scene, keep);
	float highlight = smoothstep(highlight_from, 1.0, luminance) * highlight_keep;
	float warm = smoothstep(warm_from, warm_to, scene.r - scene.b) * warm_keep;
	float share = clamp(amount, 0.0, 1.0) * (1.0 - highlight) * (1.0 - warm);

	return clamp(mix(scene, target, share), 0.0, 1.0);
}

void fragment() {
	vec3 scene = texture(screen_texture, SCREEN_UV).rgb;

	if (charge_amount > 0.0) {
		scene = tinted(scene, charge_tint, charge_keep, charge_amount);
	}

	if (blast_amount > 0.0) {
		scene = tinted(scene, blast_tint, blast_keep, blast_amount);
	}

	COLOR = vec4(scene, 1.0);
}
