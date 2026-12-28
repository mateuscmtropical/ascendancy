shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

// The black sun behind who holds Eclipse (EclipseHalo): a ring of white light drawn with one pull of
// a dry brush, thick and thin, torn along its length and open where the hand let go, and the rays of
// its crown. Nothing is inside: what is dark there is he. It faces the eye and stands behind him, as
// the glory of a saint and as the last day.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// 0 is not there; 1 is whole; more flares.
instance uniform float share : hint_range(0.0, 2.0) = 0.0;
const float RING = 0.46;
// How high over his feet its middle is (m).
instance uniform float high = 1.32;

varying vec2 spot;
// How high over his feet (m).
varying float above;


void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - centre);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
	vec3 up = cross(to_eye, right);
	float size = length(MODEL_MATRIX[0].xyz) * (0.7 + 0.3 * min(share, 1.0) + 0.25 * max(share - 1.0, 0.0));
	vec3 world = centre - to_eye * 0.55 + (right * (UV.x - 0.5) + up * (0.5 - UV.y)) * size;

	spot = UV * 2.0 - 1.0;
	above = world.y - centre.y + high;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}


void fragment() {
	float far = length(spot);
	float turn = atan(spot.y, spot.x) / TAU;
	// The seam of the angle is hidden by going round a circle in the noise.
	vec2 round_it = spot / max(far, 0.001);
	float slow = texture(noise, round_it * 0.23 + vec2(TIME * 0.03, 0.0)).r;
	float quick = texture(noise, round_it * 0.9 + vec2(0.0, TIME * 0.09)).r;
	float rays = texture(noise, round_it * 2.3 + vec2(TIME * 0.05, far * 0.12 - TIME * 0.2)).r;
	float whole = min(share, 1.0);
	// The ring closes as it is drawn, both ways from its foot.
	float drawn = smoothstep(0.0, 0.05, min(share * 1.7, 1.0) * 1.06 - abs(fract(turn + 0.25 + 0.5) - 0.5) * 2.0);
	float wide = 0.007 + 0.04 * smoothstep(0.36, 0.68, slow);
	float across = (far - RING - (slow - 0.5) * 0.05 - (quick - 0.5) * 0.014) / wide;
	// The hairs of the brush run dry: streaks along the stroke, more of them where it is thick.
	float hairs = texture(noise, vec2(across * 0.21 + 0.4, turn * 1.6 + slow * 0.2)).r;
	float dry = smoothstep(0.3, 0.46, hairs + 0.3 * (1.0 - abs(across)) - 0.12 * smoothstep(0.4, 0.7, quick));
	float ring = smoothstep(1.0 + fwidth(across), 1.0, abs(across)) * dry * drawn;

	ring *= smoothstep(0.0, 0.06, abs(fract(turn + 0.09) - 0.5) - 0.035);
	float outside = max(far - RING, 0.0);
	float crown = smoothstep(0.42, 0.85, rays + 0.16 * share) * exp(-outside * (9.0 - 3.0 * share)) * exp(min(far - RING, 0.0) * 16.0) * drawn;
	float glow = exp(-abs(far - RING) * 26.0) * 0.22 * drawn;
	float light = (ring * 1.5 + crown * 0.75 + glow) * whole * (0.75 + 0.5 * max(share - 0.5, 0.0));
	// It rises out of the ground, with no line on it.
	float fade = smoothstep(1.0, 0.8, far) * smoothstep(0.02, 0.75, above);

	ALBEDO = vec3(1.0, 0.985, 1.0) * light * fade;
	ALPHA = clamp(ring * whole * 0.9, 0.0, 1.0) * fade;
}
