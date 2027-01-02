shader_type spatial;
render_mode cull_back;

// O pano pintado das abóbadas dos salões nobres da masmorra (tools_src/hall_arts.py): cor de afresco com estrelas ou
// losangos de ouro em folha, desenhados pela posição em metros que a peça traz no UV. Sem textura.

uniform vec3 ground : source_color = vec3(0.038, 0.085, 0.3);
uniform vec3 leaf : source_color = vec3(0.95, 0.72, 0.3);
uniform float cell = 1.15;
uniform float size = 0.3;
uniform float points = 6.0;
// 0: cada marca fora do prumo e de um tamanho; 1: todas em fileira, como num brocado.
uniform float order = 0.0;
uniform float own_light = 0.16;


float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}


float cloud(vec2 at) {
	vec2 whole = floor(at);
	vec2 part = smoothstep(0.0, 1.0, at - whole);

	return mix(
		mix(hash(whole), hash(whole + vec2(1.0, 0.0)), part.x),
		mix(hash(whole + vec2(0.0, 1.0)), hash(whole + vec2(1.0, 1.0)), part.x),
		part.y
	);
}


void fragment() {
	vec2 at = UV * 2.0 / cell;

	at.x += order * 0.5 * mod(floor(at.y), 2.0);

	vec2 whole = floor(at);
	float luck = hash(whole);
	vec2 off = (at - whole - 0.5) - (1.0 - order) * 0.36 * (vec2(luck, hash(whole + 7.3)) - 0.5);
	float reach = size * mix(0.55 + 0.75 * luck * luck, 1.0, order);
	float way = atan(off.y, off.x) + (1.0 - order) * luck * 6.28;
	float edge = reach * (0.52 + 0.48 * pow(0.5 + 0.5 * cos(way * points), 2.0));
	float far = length(off);
	float soft = max(fwidth(at.x) + fwidth(at.y), 0.001) * 0.7;
	float gilt = 1.0 - smoothstep(edge - soft, edge + soft, far);
	// De longe a marca some no fundo em vez de cintilar.
	float stain = 0.72 + 0.5 * cloud(UV * 1.7) * cloud(UV * 5.0 + 3.0) + 0.16 * cloud(UV * 23.0);

	gilt *= 1.0 - smoothstep(0.5, 1.4, soft / size);
	ALBEDO = mix(ground * stain, leaf * (0.75 + 0.35 * luck), gilt) * COLOR.rgb;
	METALLIC = gilt * 0.65;
	ROUGHNESS = mix(0.85, 0.38, gilt);
	SPECULAR = 0.3;
	EMISSION = mix(ground * 0.55, leaf * 1.5, gilt) * own_light * COLOR.rgb;
}
