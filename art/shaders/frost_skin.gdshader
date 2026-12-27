shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled, cull_back;

// The frost over a chilled creature (Chill, material_overlay): white-blue on the edges and on what
// looks up, in ragged patches, so the body under it still shows.

uniform vec3 frost_color : source_color = vec3(0.7, 0.9, 1.0);

varying vec3 spot;
varying float upward;


void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upward = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}


void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float patches = 0.5 + 0.5 * sin(spot.x * 19.0 + sin(spot.y * 13.0) * 2.0) * sin(spot.z * 17.0 + spot.y * 11.0);

	ALBEDO = frost_color;
	ALPHA = clamp(0.16 + rim * 0.6 + smoothstep(0.45, 0.8, patches) * 0.18 + max(upward, 0.0) * 0.18, 0.0, 0.8);
}
