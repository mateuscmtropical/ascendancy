shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The wind of GustSpell (GustWave): long streaks tearing along a curved veil, solid at its foot and
// ragged at the top, bright on the front edge while it runs and torn to threads as it dies. What is
// behind it bends: air is seen by what it moves.

instance uniform vec4 tint : source_color = vec4(0.7, 1.0, 0.88, 1.0);
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
// Below 1 it lets more of the hero inside be seen (the held spell).
instance uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 1.55;
// How far (of the screen) it bends what is behind it, and how much of the veil is only that.
uniform float bend = 0.035;
uniform float glass = 0.6;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;


float hash(vec2 point) {
	point = fract(point * vec2(0.3183, 0.3678) + 0.1) * 17.0;

	return fract(point.x * point.y * (point.x + point.y));
}


float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);

	blend = blend * blend * (3.0 - 2.0 * blend);

	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), blend.x), blend.y);
}


void fragment() {
	// Rounded: interpolated, the 1 of the middle veil is a hair off and flips pixel by pixel.
	float which = floor(UV2.x + 0.5);
	float side = which == 1.0 ? -1.0 : 1.0;
	// Long along the arc, thin across it, sliding opposite ways on each veil.
	vec2 flow = vec2(UV.x * 5.0 + side * progress * 4.0 + which * 7.0, UV.y * 11.0 + UV.x * 3.0 * side);
	float streaks = noise(flow) * 0.65 + noise(flow * vec2(2.0, 2.3) + 4.0) * 0.35;
	float torn = mix(0.36, 0.72, progress);
	float body = smoothstep(torn, torn + 0.16, streaks);
	float bright = smoothstep(torn + 0.14, torn + 0.3, streaks);
	float ends = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	float edges = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.55, UV.y);
	float life = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.45, 1.0, progress));
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + VERTEX.z;

	float veil = ends * edges * life * smoothstep(0.0, 0.25, behind);
	// Fine threads over the streaks, long and quick.
	float threads = smoothstep(0.86, 1.0, sin(UV.y * 70.0 + noise(flow * 0.7) * 9.0))
			* smoothstep(0.35, 0.6, noise(vec2(UV.x * 3.0 + side * progress * 6.0, UV.y * 5.0 + which)));
	float light = clamp(body * 0.5 + bright * 0.5 + threads * 0.35, 0.0, 1.0) * strength;
	vec2 slip = vec2(streaks - 0.5, noise(flow * 1.6 + 9.0) - 0.5) * bend * veil;
	vec3 seen = textureLod(screen_texture, SCREEN_UV + slip, 0.0).rgb;

	ALBEDO = mix(seen, mix(tint.rgb * 0.85, vec3(1.0), clamp(bright + threads * 0.6, 0.0, 1.0)) * energy, light);
	ALPHA = clamp(max(light, glass), 0.0, 1.0) * veil;
}
