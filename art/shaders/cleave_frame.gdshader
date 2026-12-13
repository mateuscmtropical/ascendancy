shader_type canvas_item;
render_mode unshaded;
// Quadro de impacto do corte desenhado (CleaveFrame): o mundo parado vira dois tons e a linha que o
// jogador riscou o atravessa. phase de 0 a 3: de 0 a 1 a cena em tinta azul e claro, com o anel de
// runas em volta do corte; de 1 a 2 os tons invertem e riscos correm ao longo da lâmina; de 2 a 3 um
// clarão some revelando o mundo. O desenho mede em alturas de tela a partir de impact_center, girado
// por blade_angle (o ângulo do risco na tela). plain (reduzir clarões): só o claro, na opacidade
// cover.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform sampler2D runes_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float phase : hint_range(0.0, 3.0) = 0.0;
uniform vec2 impact_center = vec2(0.5, 0.5);
uniform float blade_angle = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 1.0;
uniform bool plain = false;
uniform vec3 ink : source_color = vec3(0.03, 0.04, 0.13);
uniform vec3 deep_blue : source_color = vec3(0.12, 0.2, 0.58);
uniform vec3 pale : source_color = vec3(0.86, 0.95, 1.0);
uniform vec3 white_hot : source_color = vec3(1.0, 1.0, 0.98);
uniform float ring_radius = 0.34;
// Quanto do mundo de verdade fica à vista por baixo da tinta, e o pico do clarão do fim: o quadro
// apagava a cena inteira e não se via o que o corte acertou (relatório de 2026-12-09, A24).
uniform float world_share : hint_range(0.0, 1.0) = 0.55;
uniform float flash_peak : hint_range(0.0, 1.0) = 0.6;

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

float hash_of(float value) {
	return fract(sin(value * 127.1) * 43758.5453);
}

// A cena em dois tons: 0 tinta, 1 claro, com a borda um pouco macia para não serrilhar.
float two_tone(vec2 uv) {
	return smoothstep(0.5, 0.56, dot(texture(screen_texture, uv).rgb, LUMA));
}

float runes_at(vec2 offset, float radius, float turn) {
	vec2 turned = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * offset;

	return texture(runes_mask, turned / (radius * 2.0) + 0.5).r;
}

// A lâmina: fina, atravessando a tela inteira e afinando para as pontas.
float blade_line(float across, float along, float width) {
	float taper = 1.0 - smoothstep(0.5, 1.3, abs(along)) * 0.7;

	return 1.0 - smoothstep(width * taper * 0.55, width * taper, abs(across));
}

// Os dois lados do corte já escorregam um pouco; o anel de runas fica em volta do golpe.
vec3 inked_world(vec2 uv, vec2 offset, float along, float across, float aspect, float progress) {
	vec2 slip = vec2(cos(blade_angle) / aspect, sin(blade_angle)) * sign(across) * 0.012 * progress;
	float light = two_tone(uv + slip);
	float ring = runes_at(offset, ring_radius * (0.94 + 0.12 * progress), progress * 0.2);
	float rays = step(0.8, hash_of(floor(along * 90.0))) * exp(-abs(across) * 7.0);
	float glare = clamp(0.012 / (abs(across) + 0.004) - 0.12, 0.0, 1.0);
	vec3 color = mix(mix(ink, deep_blue, exp(-abs(across) * 2.6)), pale, light);

	color = mix(color, texture(screen_texture, uv + slip).rgb, world_share);
	color = mix(color, pale, rays * 0.5);
	color = mix(color, mix(pale, ink, light * 0.85), ring);
	color = mix(color, white_hot, glare);

	return mix(color, white_hot, blade_line(across, along, mix(0.02, 0.011, progress)));
}

vec3 reversed_world(vec2 uv, vec2 offset, float along, float across, float progress) {
	float light = 1.0 - two_tone(uv);
	float lane = floor(across * 46.0);
	float speed = 0.5 + hash_of(lane) * 0.6;
	float run = fract(along * speed + hash_of(lane + 9.0) - progress * 1.4);
	float dash = smoothstep(0.0, 0.08, run) * (1.0 - smoothstep(0.2, 0.45, run));
	float streak = step(0.72, hash_of(lane + 3.0)) * dash;
	float ring = runes_at(offset, ring_radius * (1.08 + 0.3 * progress), 0.2 + progress * 0.3);
	vec3 color = mix(ink, mix(deep_blue, pale, 0.12), light * 0.55);

	color = mix(color, texture(screen_texture, uv).rgb, world_share);
	color = mix(color, pale, streak * 0.85);
	color = mix(color, pale, ring * 0.9);

	return mix(color, white_hot, blade_line(across, along, mix(0.011, 0.03, progress)));
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 offset = (SCREEN_UV - impact_center) * vec2(aspect, 1.0);
	float along = dot(offset, vec2(cos(blade_angle), sin(blade_angle)));
	float across = dot(offset, vec2(-sin(blade_angle), cos(blade_angle)));
	float progress = fract(phase);
	float stage = floor(phase);

	if (plain) {
		COLOR = vec4(pale, cover);
	} else if (stage < 1.0) {
		COLOR = vec4(inked_world(SCREEN_UV, offset, along, across, aspect, progress), cover);
	} else if (stage < 2.0) {
		COLOR = vec4(reversed_world(SCREEN_UV, offset, along, across, progress), cover);
	} else {
		COLOR = vec4(white_hot, (1.0 - smoothstep(-0.3, 1.0, progress)) * flash_peak * cover);
	}
}
