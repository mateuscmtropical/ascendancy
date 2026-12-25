shader_type spatial;

// O olho do gato (StreetCat): bola clara com a fenda em pé, mais aberta quando wide sobe.

uniform vec3 iris : source_color = vec3(0.55, 0.62, 0.16);
uniform float wide : hint_range(0.0, 1.0) = 0.2;

varying vec3 way;

void vertex() {
	way = normalize(VERTEX);
}

void fragment() {
	float slit = length(way.xy * vec2(mix(5.2, 1.8, wide), 1.25));
	float rim = smoothstep(0.72, 0.95, length(way.xy));

	ALBEDO = mix(iris * (0.75 + 0.35 * way.y), vec3(0.01), max(1.0 - smoothstep(0.85, 1.0, slit), rim));
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
