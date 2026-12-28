shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A thread of lightning that leaps from where the orb broke (ShotBloom), along the quad's Y, turned
// to the camera round it. It draws itself anew many times a second and thins out.

uniform vec3 tint : source_color = vec3(0.35, 0.62, 1.0);
uniform float energy = 4.0;
uniform float redraws = 26.0;

instance uniform float age : hint_range(0.0, 1.0) = 0.0;
instance uniform float seed = 0.0;

float hash(float value) {
	return fract(sin(value * 91.3458) * 47453.5453);
}

float jag(float along, float draw) {
	float cell = floor(along);

	return mix(hash(cell + draw), hash(cell + 1.0 + draw), fract(along)) * 2.0 - 1.0;
}

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 along = MODEL_MATRIX[1].xyz;
	vec3 across = normalize(cross(along, CAMERA_POSITION_WORLD - middle));

	across *= length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX
		* vec4(middle + across * VERTEX.x + along * VERTEX.y, 1.0);
}

void fragment() {
	float draw = floor(TIME * redraws + seed * 7.0) * 3.7 + seed * 53.0;
	float along = 1.0 - UV.y;
	float bent = (jag(along * 5.0, draw) * 0.24 + jag(along * 13.0, draw + 31.0) * 0.1)
		* smoothstep(0.0, 0.2, along);
	float beside = abs(UV.x - 0.5 - bent);
	float thin = 1.0 - along * 0.75;
	float core = smoothstep(0.035 * thin, 0.0, beside);
	float glow = exp(-beside * 16.0) * 0.4;
	float grown = smoothstep(along - 0.1, along, age * 6.0);
	float lit = 0.55 + 0.45 * step(0.3, hash(draw));

	ALBEDO = (mix(tint, vec3(1.0), core * 0.8) * core + tint * glow)
		* energy * thin * grown * lit * pow(1.0 - age, 1.2) * smoothstep(0.5, 0.35, abs(UV.x - 0.5));
}
