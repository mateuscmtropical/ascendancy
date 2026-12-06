shader_type canvas_item;
// O mundo atrás do inventário, borrado e escurecido (como o Genshin pausa e desfoca o jogo).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_level = 3.5;
uniform vec4 tint : source_color = vec4(0.06, 0.09, 0.16, 0.45);

void fragment() {
	vec3 world = textureLod(screen_texture, SCREEN_UV, blur_level).rgb;

	COLOR = vec4(mix(world, tint.rgb, tint.a), 1.0);
}
