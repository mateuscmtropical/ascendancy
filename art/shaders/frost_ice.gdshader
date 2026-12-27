shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The ice of FrostSpell (FrostSpike): deep blue at the foot, pale at the tips, lit from inside while
// it is young (born: the flash of coming out), white along the edges seen from the side, fractures
// at two depths that slide against each other as the eye moves, and points that catch the light.
// Solid (no transparency): cheap and it never sorts wrong.

instance uniform float melted : hint_range(0.0, 1.0) = 0.0;
instance uniform float born : hint_range(0.0, 1.0) = 0.0;
uniform vec3 deep_color : source_color = vec3(0.05, 0.26, 0.60);
uniform vec3 pale_color : source_color = vec3(0.62, 0.90, 1.0);
uniform vec3 rim_color : source_color = vec3(0.70, 0.95, 1.0);
uniform vec3 inner_color : source_color = vec3(0.10, 0.62, 1.0);
uniform float glow = 0.6;
// How far under the face (m) the second layer of fractures is.
uniform float depth = 0.13;

varying vec3 spot;
varying vec3 eye;


float hash(vec3 cell) {
	cell = fract(cell * 0.3183 + 0.1) * 17.0;

	return fract(cell.x * cell.y * cell.z * (cell.x + cell.y + cell.z));
}


float fractures(vec3 at) {
	float bend = sin(at.z * 17.0) * 2.0 + sin(at.x * 11.0 + at.y * 5.0);

	return smoothstep(0.90, 1.0, abs(sin(at.x * 19.0 + at.y * 8.0 + bend)))
			+ 0.6 * smoothstep(0.94, 1.0, abs(sin(at.z * 23.0 - at.y * 11.0 + bend * 0.7)));
}


void vertex() {
	spot = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}


void fragment() {
	float high = clamp(UV.y, 0.0, 1.0);
	vec3 seen = normalize(spot - eye);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - facing, 2.2);
	float near = fractures(spot);
	float inside = fractures(spot + seen * depth);
	vec3 ice = mix(deep_color, pale_color, smoothstep(0.05, 0.95, high));
	vec3 cell = floor(spot * 34.0);
	float glint = step(0.965, hash(cell)) * pow(0.5 + 0.5 * sin(dot(seen, vec3(41.0, 23.0, 57.0)) + hash(cell + 3.0) * 40.0), 12.0);
	float core = facing * facing * (1.0 - high * 0.6);

	ALBEDO = mix(ice, vec3(1.0), clamp(near * 0.35 + rim * 0.4 + melted * 0.3, 0.0, 1.0));
	ROUGHNESS = 0.14;
	SPECULAR = 0.75;
	EMISSION = ((ice * 0.25 + inner_color * (core * 0.55 + inside * 0.8) + rim_color * rim * 1.1) * glow
			+ glint * vec3(1.6) + born * (inner_color * 1.8 + rim_color * rim * 2.0)) * (1.0 - melted);
}
