shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The trail of a dart (StarDart): a strip whose NORMAL is its own way, opened here to the camera.
// UV.y runs from the tail (0) to the dart (1), UV2.x is the width (m).

instance uniform vec4 tint : source_color = vec4(0.7, 0.6, 1.0, 1.0);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 1.9;
uniform float cover = 0.95;


void vertex() {
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// Flying straight away from the eye it has no side to open to.
	vec3 side = cross(NORMAL / max(length(NORMAL), 0.001), to_camera);

	VERTEX += side / max(length(side), 0.001) * (UV.x - 0.5) * UV2.x * (0.15 + 0.85 * UV.y);
}


void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float body = smoothstep(0.0, 0.9, across);

	float light = body * pow(clamp(UV.y, 0.0, 1.0), 1.4) * fade;

	ALBEDO = mix(pow(tint.rgb, vec3(2.9)), vec3(1.0), smoothstep(0.7, 1.0, across) * UV.y * UV.y) * energy * light;
	ALPHA = light * cover;
}
