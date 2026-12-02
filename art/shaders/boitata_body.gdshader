shader_type spatial;

// Corpo do Boitatá: escamas escuras com luz em três faixas de borda macia e brilho de escama molhada, e tudo o que
// a pintura traz de quente (olhos, boca, barriga, frestas entre as escamas, raiz da crista) acende sozinho como
// brasa, pulsando numa onda que corre pelo corpo. UV2.y é o lugar ao longo do corpo (0 focinho, 1 rabo).

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_depth = 1.0;
uniform float ember_energy = 2.6;
// Vermelho da pintura a partir do qual ela vira brasa (x começa, y cheia).
uniform vec2 ember_range = vec2(0.42, 0.8);
uniform float body_length = 14.0;
uniform float pulse_speed = 1.4;
uniform float pulse_per_meter = 0.55;
uniform float pulse_share = 0.3;
uniform vec3 rim_color : source_color = vec3(1.0, 0.38, 0.1);
uniform float rim_energy = 0.35;
uniform float gloss_energy = 0.16;
// 1 = fogo normal; sobe no rugido e cai quando ele é atordoado (por instância: cada bicho tem o seu).
instance uniform float burn = 1.0;

varying float along_body;


float ember_heat(vec3 paint) {
	float warmth = smoothstep(0.12, 0.4, paint.r - paint.b);

	return smoothstep(ember_range.x, ember_range.y, paint.r) * warmth;
}


float soft_bands(float lit) {
	return smoothstep(0.3, 0.42, lit) * 0.55 + smoothstep(0.6, 0.74, lit) * 0.45;
}


void vertex() {
	along_body = UV2.y * body_length;
}


void fragment() {
	vec3 paint = texture(albedo_texture, UV).rgb;
	float heat = ember_heat(paint);
	float pulse = 1.0 + sin(TIME * pulse_speed + along_body * pulse_per_meter) * pulse_share;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	ALBEDO = paint * (1.0 - heat * 0.7);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = 0.5;
	EMISSION = (paint * heat * ember_energy * pulse + rim_color * rim * rim_energy) * burn;
}


void light() {
	float lit = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float gloss = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 48.0);

	DIFFUSE_LIGHT += soft_bands(lit) * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += smoothstep(0.35, 0.6, gloss) * gloss_energy * ATTENUATION * LIGHT_COLOR / PI;
}
