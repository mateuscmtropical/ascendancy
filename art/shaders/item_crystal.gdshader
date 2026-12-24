shader_type spatial;
// Cut crystal with a light of its own: each face keeps one tone, the inside shows through as slow veins that shift with the
// view, and the edges of the silhouette burn brighter.

uniform vec3 deep : source_color = vec3(0.05, 0.16, 0.6);
uniform vec3 clear : source_color = vec3(0.35, 0.75, 1.0);
uniform vec3 spark : source_color = vec3(0.86, 0.98, 1.0);
uniform float glow : hint_range(0.0, 3.0) = 0.55;
uniform float vein_scale = 42.0;

varying vec3 spot;
varying vec3 looked_from;

void vertex() {
	spot = VERTEX;
	looked_from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float lump(vec3 place) {
	vec3 cell = floor(place);
	vec3 share = smoothstep(0.0, 1.0, fract(place));
	float total = 0.0;

	for (int index = 0; index < 8; index++) {
		vec3 corner = vec3(float(index & 1), float(index >> 1 & 1), float(index >> 2 & 1));
		vec3 weight = mix(1.0 - share, share, corner);

		total += weight.x * weight.y * weight.z * fract(sin(dot(cell + corner, vec3(127.1, 311.7, 74.7))) * 43758.5453);
	}

	return total;
}

void fragment() {
	vec3 inward = normalize(spot - looked_from);
	float near = lump(spot * vein_scale);
	float far = lump((spot + inward * 0.03) * vein_scale * 0.7 + 7.0);
	float veins = smoothstep(0.42, 0.5, near) * (1.0 - smoothstep(0.5, 0.58, near)) * 0.5 + smoothstep(0.4, 0.7, far) * 0.5;
	float facet = clamp(dot(NORMAL, normalize(vec3(-0.45, 0.65, 0.6))) * 0.5 + 0.5, 0.0, 1.0);
	float edge = pow(1.0 - clamp(NORMAL.z, 0.0, 1.0), 2.4);
	vec3 color = mix(deep, clear, clamp(facet * facet * 1.1 + veins * 0.4, 0.0, 1.0));

	color = mix(color, spark, clamp(edge * 0.55 + smoothstep(0.93, 0.98, facet) * 0.8 + veins * facet * 0.25, 0.0, 1.0));
	ALBEDO = color * 0.7;
	EMISSION = color * glow;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
}
