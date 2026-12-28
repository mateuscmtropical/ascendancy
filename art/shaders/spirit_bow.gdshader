shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;

// The crystallised lightning of the spirit bow and of its arrows (SpiritBow, MagicArrow): nearly
// white in the middle, its colour burning on the edges, light that runs up the limbs and beats.
// UV.y goes from the grip (0) to the tip (1) of a limb and it grows out of the grip in that order,
// white where it is being made. UV2.x: 1 on the thorns, that come out after the limb under them.

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.38, 1.0);
// 0: nothing yet, 1: whole.
instance uniform float grow : hint_range(0.0, 1.0) = 1.0;
// 0: the string at rest, 1: drawn to the cheek.
instance uniform float bend : hint_range(0.0, 1.0) = 0.0;
// How bright it burns, for the charge and the shot.
instance uniform float heat : hint_range(0.0, 3.0) = 0.0;
// 0: whole, 1: come undone.
instance uniform float undone : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 bend_metres = vec2(0.24, 0.1);
uniform float energy = 1.25;

varying vec3 spot;


void vertex() {
	float pulled = UV.y * UV.y * bend;
	float made = clamp((grow * 1.25 - UV.y) / 0.25, 0.0, 1.0);

	// A thorn comes out of the limb: it is drawn in to its own root until then.
	VERTEX = mix(VERTEX, CUSTOM0.xyz, UV2.x * (1.0 - made));
	VERTEX.z += pulled * bend_metres.x;
	VERTEX.y -= sign(VERTEX.y) * pulled * bend_metres.y;
	spot = VERTEX;
}


void fragment() {
	// Interpolated past the edge of a tiny triangle, a bare normal or a negative pow is not a number,
	// and the glow opens that one pixel into a white disc.
	float facing = min(abs(dot(NORMAL / max(length(NORMAL), 0.001), normalize(VIEW))), 1.0);
	float rim = pow(1.0 - facing, 1.5);
	float grain = texture(noise, spot.yz * 1.7 + vec2(0.0, -TIME * 0.5)).r;
	float vein = smoothstep(0.1, 0.0, abs(fract(UV.y * 3.0 - TIME * 1.6 + grain * 0.7) - 0.5));
	float beat = 0.85 + 0.15 * sin(TIME * 9.0 - UV.y * 12.0);
	float seam = smoothstep(0.16, 0.0, abs(UV.y - grow * 1.1)) * step(grow, 0.99);
	float eaten = undone * 1.25 - texture(noise, spot.yx * 2.3 + spot.zz * 1.3).r;

	if (UV.y > grow * 1.12 || eaten > 0.0) {
		discard;
	}

	float burning = smoothstep(-0.16, 0.0, eaten) * step(0.001, undone);
	vec3 deep = pow(tint.rgb, vec3(4.2)) * 0.8;
	vec3 edge = mix(tint.rgb, deep, 0.82);
	vec3 white = mix(tint.rgb, vec3(1.0, 0.99, 0.95), 0.86);
	float core = clamp(pow(facing, 2.6) * mix(0.95, 0.6, grain) + vein * 0.35 + heat * 0.12, 0.0, 1.0);
	vec3 body = mix(edge, white, core * mix(1.0, 0.72, UV2.x * UV2.y));

	body = mix(body, vec3(1.0), clamp(seam + burning, 0.0, 1.0));
	ALBEDO = body * energy * beat * (1.0 + heat * 0.32 + vein * 0.35 + (seam + burning) * 1.5);
	ALPHA = 1.0;
}
