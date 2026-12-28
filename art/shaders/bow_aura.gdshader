shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The halo of the spirit bow (the next pass of spirit_bow.gdshader, whose instance uniforms it
// declares in the same order): a sheath of its colour that licks off the crystal like a flame,
// strong enough to hold the shape against a sky at noon. COLOR is the way out of the limb.

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.38, 1.0);
instance uniform float grow : hint_range(0.0, 1.0) = 1.0;
instance uniform float bend : hint_range(0.0, 1.0) = 0.0;
instance uniform float heat : hint_range(0.0, 3.0) = 0.0;
instance uniform float undone : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 bend_metres = vec2(0.24, 0.1);
uniform float width = 0.017;
uniform float energy = 1.15;
uniform float cover = 0.4;

varying vec3 spot;
varying float lick;


void vertex() {
	float pulled = UV.y * UV.y * bend;
	vec3 out_way = COLOR.rgb * 2.0 - 1.0;
	float made = clamp((grow * 1.25 - UV.y) / 0.25, 0.0, 1.0);

	VERTEX = mix(VERTEX, CUSTOM0.xyz, UV2.x * (1.0 - made));
	lick = textureLod(noise, VERTEX.yz * 1.1 + vec2(TIME * 0.35, -TIME * 0.9), 0.0).r;
	VERTEX += out_way * width * (0.45 + 1.5 * lick) * (1.0 + 0.5 * heat);
	VERTEX.y += lick * 0.03;
	VERTEX.z += pulled * bend_metres.x;
	VERTEX.y -= sign(VERTEX.y) * pulled * bend_metres.y;
	spot = VERTEX;
}


void fragment() {
	// Interpolated past the edge of a tiny triangle, a bare normal or a negative pow is not a number,
	// and the glow opens that one pixel into a white disc.
	float facing = min(abs(dot(NORMAL / max(length(NORMAL), 0.001), normalize(VIEW))), 1.0);
	float flame = texture(noise, spot.yx * vec2(1.5, 2.6) + vec2(-TIME * 1.1, TIME * 0.3)).r;
	float light = smoothstep(0.3, 0.75, flame) * mix(0.35, 1.0, facing) * (1.0 - undone);

	if (UV.y > grow * 1.12) {
		discard;
	}

	light = clamp(light * (0.75 + 0.35 * heat), 0.0, 1.0);
	ALBEDO = pow(tint.rgb, vec3(2.2)) * energy * light * (1.0 + 0.5 * heat);
	ALPHA = light * cover;
}
