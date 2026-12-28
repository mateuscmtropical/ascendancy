shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

// The dark line around the bow of light (the next pass of spirit_bow.gdshader, whose instance
// uniforms it declares in the same order): it holds the shape against a road or a sky at noon.

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.38, 1.0);
instance uniform float grow : hint_range(0.0, 1.0) = 1.0;
instance uniform float bend : hint_range(0.0, 1.0) = 0.0;
instance uniform float heat : hint_range(0.0, 3.0) = 0.0;
instance uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform vec2 bend_metres = vec2(0.17, 0.07);
uniform float width = 0.011;


void vertex() {
	float pulled = UV.y * UV.y * bend;

	VERTEX += NORMAL * width;
	VERTEX.z += pulled * bend_metres.x;
	VERTEX.y -= sign(VERTEX.y) * pulled * bend_metres.y;
}


void fragment() {
	if (UV.y > grow) {
		discard;
	}

	ALBEDO = pow(tint.rgb, vec3(2.6)) * vec3(0.13, 0.05, 0.12) + vec3(0.012, 0.004, 0.012);
}
