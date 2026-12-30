shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled;

// The body the dash leaves behind (DashTrail): a shape of cold light that keeps its edge, comes apart
// in strands from the back and is carried off the way he came from.

uniform vec3 heart : source_color = vec3(0.07, 0.2, 0.52);
uniform vec3 edge : source_color = vec3(0.62, 0.9, 1.0);
uniform float energy = 1.7;
// How far (m) the last strands are drawn out.
uniform float drawn_out = 1.1;
// 0 = just left, 1 = gone.
instance uniform float age = 1.0;
// The way of the dash, in the world.
instance uniform vec3 way = vec3(0.0, 0.0, 1.0);

varying float strand;


float grain(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	vec4 corners = fract(sin(vec4(
		dot(cell, vec2(127.1, 311.7)),
		dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7)),
		dot(cell + vec2(1.0), vec2(127.1, 311.7))
	)) * 43758.5453);

	return mix(mix(corners.x, corners.y, part.x), mix(corners.z, corners.w, part.x), part.y);
}


void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), way));

	// strands run along the way: the grain only changes up and across
	strand = grain(vec2(place.y * 13.0, dot(place, across) * 9.0));
	place -= way * drawn_out * age * age * (0.15 + strand * strand);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
}


void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.7);
	float left = 1.0 - age;

	ALBEDO = mix(heart, edge * energy, rim);
	ALPHA = (0.2 + 0.75 * rim) * left * smoothstep(age - 0.25, age + 0.1, strand + 0.12);
}
