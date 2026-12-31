shader_type spatial;
render_mode blend_add, unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// O vitral que o luar desenha no chão (HallMoon): uma caixa de lado 1 deitada para onde a luz corre, e
// o desenho cai em tudo que está dentro dela e olha para cima. É um decalque feito à mão porque a caixa
// é torta: a do Decal do motor só pode ser reta, e torta o desenho saía cortado em quadrados na tela.

uniform sampler2D panes : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float energy = 0.26;
uniform vec2 seen_from = vec2(58.0, 72.0);
// Até esta distância (m) o desenho sai inteiro; o dobro dela, com metade dos pontos.
uniform float sharp_until = 10.0;

// O mundo visto da caixa: uma linha por eixo dela.
varying flat vec4 across;
varying flat vec4 above;
varying flat vec4 along;


void vertex() {
	mat4 rows = transpose(inverse(MODEL_MATRIX));

	across = rows[0];
	above = rows[1];
	along = rows[2];
}


void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec4 world = INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0);
	vec3 at = vec3(dot(across, world), dot(above, world), dot(along, world));
	vec3 slope = normalize(cross(dFdx(world.xyz), dFdy(world.xyz)));
	float away = length(seen.xyz / seen.w);
	float inside = step(max(abs(at.x), max(abs(at.y), abs(at.z))), 0.5);
	// O nível de detalhe sai da distância: pelo vizinho na tela, a beira de quem pisa no desenho piscava.
	float detail = max(log2(away / sharp_until), 0.0);

	inside *= smoothstep(0.35, 0.7, abs(slope.y)) * (1.0 - smoothstep(0.0, 0.5, at.y));
	inside *= 1.0 - smoothstep(seen_from.x, seen_from.y, away);
	ALBEDO = textureLod(panes, at.xz + 0.5, detail).rgb * inside * energy;
}
