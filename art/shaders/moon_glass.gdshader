shader_type spatial;

// Vitral com a lua atrás: losangos de vidro num caixilho de chumbo, quase todos do azul do luar, alguns fundos e
// uns poucos cor de âmbar ou de vinho. Só ele brilha: a luz que ele põe no salão é dos feixes (HallMoon). A UV
// vem em metros.

uniform vec3 pale : source_color = vec3(0.56, 0.72, 1.0);
uniform vec3 deep : source_color = vec3(0.1, 0.24, 0.62);
uniform vec3 amber : source_color = vec3(1.0, 0.6, 0.22);
uniform vec3 wine : source_color = vec3(0.62, 0.1, 0.16);
// Lado do losango, em metros, e quanto dele é chumbo.
uniform float pane_size = 0.34;
uniform float lead_width = 0.09;
uniform float strength = 1.35;

varying vec3 world_point;


float random_at(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * 0.1031);

	mixed += dot(mixed, mixed.yzx + 33.33);

	return fract((mixed.x + mixed.y) * mixed.z);
}


void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	vec2 across = vec2(UV.x + UV.y * 0.62, UV.x - UV.y * 0.62) / pane_size;
	vec2 cell = floor(across);
	vec2 from_middle = abs(fract(across) - 0.5) * 2.0;
	float blur = max(fwidth(across.x), fwidth(across.y));
	float lead = smoothstep(1.0 - lead_width * 2.0 - blur, 1.0 - lead_width + blur, max(from_middle.x, from_middle.y));
	float draw = random_at(cell + floor(world_point.xz * 0.05) * 17.0);
	float shade = random_at(cell.yx + 41.0);
	vec3 glass = mix(pale, deep, smoothstep(0.55, 0.95, draw) * 0.85);

	glass = mix(glass, amber, step(0.955, draw));
	glass = mix(glass, wine, step(0.955, shade) * step(draw, 0.955));
	// Longe demais para ver o losango, a janela vira uma cor só.
	lead = mix(lead, lead_width * 1.6, smoothstep(0.35, 0.9, blur));
	glass = mix(glass, pale * 0.82, smoothstep(0.5, 1.2, blur));

	ALBEDO = vec3(0.015);
	ROUGHNESS = 0.18;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	EMISSION = glass * (0.72 + 0.56 * shade) * (1.0 - lead) * strength;
	NORMAL = normalize(NORMAL + (vec3(draw, shade, 0.5) - 0.5) * 0.12);
}
