shader_type spatial;
render_mode cull_disabled;

// Os panos dos salões da masmorra (tools_src/hall_arts.py), todos na mesma folha de brasões. O vértice diz, no vermelho,
// quanto o pano balança ali (o alto está preso), no verde o claro das dobras e no azul quanto cai da luz das velas.

uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 candle : source_color = vec3(1.0, 0.87, 0.7);
uniform float sway = 0.085;
uniform float thin = 0.34;
uniform float strength = 0.4;


void vertex() {
	vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = floor(spot.x * 0.5 + spot.z * 0.5) * 2.1;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + phase * 0.7);

	VERTEX += NORMAL * COLOR.r * sway * gust * sin(TIME * 1.35 + phase - spot.y * 1.1);
}


void fragment() {
	vec3 dye = texture(drawing, UV).rgb * COLOR.g;

	ALBEDO = dye;
	ROUGHNESS = 0.86;
	SPECULAR = 0.22;
	// O luar e o fogo do outro lado passam pelo fio.
	BACKLIGHT = dye * thin;
	EMISSION = dye * candle * COLOR.b * strength;
}
