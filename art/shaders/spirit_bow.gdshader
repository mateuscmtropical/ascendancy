shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;

// The bow and the arrows made of light (SpiritBow, MagicArrow): a crystal with a bright edge and
// currents that run through it. UV.y goes from the grip (0) to the tip (1) of a limb; it grows out
// of the grip and burns white where it is still being made. UV2.x: 1 on the feathers, thinner light.

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.38, 1.0);
// 0: nothing yet, 1: whole.
instance uniform float grow : hint_range(0.0, 1.0) = 1.0;
// 0: the string at rest, 1: drawn to the cheek.
instance uniform float bend : hint_range(0.0, 1.0) = 0.0;
// How bright it burns, for the charge and the shot.
instance uniform float heat : hint_range(0.0, 3.0) = 0.0;
// 1: the heart of the crystal is dark bronze and only the edges and the currents burn. All light, the
// bow was lost against a road or a sky at noon.
instance uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform vec2 bend_metres = vec2(0.17, 0.07);
uniform float energy = 1.55;


void vertex() {
	float pulled = UV.y * UV.y * bend;

	VERTEX.z += pulled * bend_metres.x;
	VERTEX.y -= sign(VERTEX.y) * pulled * bend_metres.y;
}


void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(1.0 - facing, mix(1.6, 3.4, dark));
	float current = 0.5 + 0.5 * sin(UV.y * 34.0 - TIME * 7.0 + sin(UV.x * 9.0 + TIME * 2.0) * 1.4);
	float vein = smoothstep(0.72, 1.0, current);
	float made = smoothstep(grow, grow - 0.12, UV.y);
	float seam = smoothstep(0.14, 0.0, abs(UV.y - grow)) * step(grow, 0.995);
	vec3 deep = pow(tint.rgb, vec3(2.6));
	vec3 core = deep * mix(vec3(0.55), vec3(0.34, 0.2, 0.3), dark);
	vec3 body = mix(core, tint.rgb, clamp(edge * mix(0.8, 1.1, dark) + vein * mix(0.35, 0.7, dark), 0.0, 1.0));

	if (UV.y > grow) {
		discard;
	}

	body = mix(body, vec3(1.0, 0.98, 0.92), clamp((edge * edge * 0.7 + vein * 0.25 + heat * 0.25) * mix(1.0, 0.45, dark) + seam, 0.0, 1.0));

	float light = made * mix(1.0, 0.62, UV2.x) + seam;

	ALBEDO = body * energy * (1.0 + heat * 0.6) * clamp(light, 0.0, 1.0);
	ALPHA = clamp(light, 0.0, 1.0) * mix(0.94, mix(0.55, 0.9, dark), UV2.x);
}
