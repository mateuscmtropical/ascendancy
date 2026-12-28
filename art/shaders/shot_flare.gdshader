shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The light that opens where a shot lands (ShotBloom), and the one round the orb in flight: a white
// heart, uneven rays drawn hard and a halo of the shot's own colour. Turned to the camera and drawn
// a little nearer to it than it is, so the body it struck does not hide it.

uniform vec3 tint : source_color = vec3(1.0, 0.75, 0.4);
uniform float energy = 1.7;
uniform float nearer = 0.45;

// 0, it has just opened; 1, gone.
instance uniform float age : hint_range(0.0, 1.0) = 0.0;
instance uniform float turn = 0.0;
// How long the rays are against the heart (the orb has short ones).
instance uniform float rays : hint_range(0.0, 1.0) = 1.0;

const float COUNT = 11.0;

float hash(float value) {
	return fract(sin(value * 91.3458 + 4.1) * 47453.5453);
}

void vertex() {
	float wide = length(MODEL_MATRIX[0].xyz) * mix(0.4, 1.0, 1.0 - pow(1.0 - age, 4.0));
	vec4 heart = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);

	heart.xy += VERTEX.xy * wide;
	heart.z += nearer;
	POSITION = PROJECTION_MATRIX * heart;
}

void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float far = length(point);
	float slice = (atan(point.y, point.x) + turn) / TAU * COUNT;
	float ray = floor(slice);
	float beside = abs(fract(slice) - 0.5 - (hash(ray + 9.0) - 0.5) * 0.5) * far * TAU / COUNT;
	float reach = mix(0.25, 1.0, hash(ray + floor(turn * 3.0))) * rays;
	float blade = smoothstep(0.075, 0.0, beside / max(1.0 - far / max(reach, 0.01), 0.001))
		* step(far, reach);
	float heart = exp(-far * far * mix(48.0, 110.0, age));
	float halo = exp(-far * far * 6.5) * 0.5;
	float fade = pow(1.0 - age, 1.5) * smoothstep(1.0, 0.75, far);

	ALBEDO = (mix(tint, vec3(1.0), clamp(heart * 1.3 + blade * 0.3, 0.0, 0.9)) * (heart * 1.5 + blade)
		+ tint * halo) * energy * fade;
}
