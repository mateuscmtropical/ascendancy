shader_type spatial;

// As telas da galeria da masmorra (tools_src/gallery_frames.py), todas na mesma folha de pinturas. O vermelho do vértice
// diz quanto da luz das velas ao lado cai ali: nenhuma lâmpada do jogo é gasta com elas.

uniform sampler2D paintings : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 candle : source_color = vec3(1.0, 0.87, 0.7);
uniform float strength = 0.42;


void fragment() {
	vec3 paint = texture(paintings, UV).rgb;
	// O verniz: a tinta escura brilha mais que a clara.
	float dark = 1.0 - dot(paint, vec3(0.3, 0.59, 0.11));

	ALBEDO = paint * 0.9;
	ROUGHNESS = mix(0.62, 0.4, dark);
	SPECULAR = 0.45;
	EMISSION = paint * candle * COLOR.r * strength;
}
