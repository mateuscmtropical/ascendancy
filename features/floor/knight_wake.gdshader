shader_type spatial;
// What the blows of the forsworn knight leave (KnightMark), first of all his slam: the two cuts crossed, burning
// in his blue, and a wave of light that runs out of them and dies. progress goes from 0 to 1.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 power : source_color = vec4(0.2, 0.55, 1.0, 1.0);
uniform float glow = 3.0;
instance uniform float progress = 0.0;
instance uniform float cuts = 1.0;
instance uniform float wave_glow = 1.0;
instance uniform float half_angle = 0.62;

float grain(vec2 at) {
	return fract(sin(dot(floor(at), vec2(127.1, 311.7))) * 43758.5453);
}

float clouds(vec2 at) {
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	float near = mix(grain(at), grain(at + vec2(1.0, 0.0)), part.x);
	float far = mix(grain(at + vec2(0.0, 1.0)), grain(at + 1.0), part.x);

	return mix(near, far, part.y);
}

// A cut through the middle along way: a hot thread that closes from its ends.
float cut(vec2 at, vec2 way, float torn) {
	float along = abs(dot(at, way));
	float aside = abs(dot(at, vec2(-way.y, way.x))) + (torn - 0.5) * 0.03;
	float reach = 0.86 * smoothstep(0.0, 0.08, progress);
	float width = 0.035 * (1.0 - along / max(reach, 0.01)) * (1.0 - progress);
	float thread = 1.0 - smoothstep(width * 0.4, width + 0.001, aside);
	float halo = 0.22 * exp(-aside * 26.0) * (1.0 - smoothstep(0.3, 1.0, along / max(reach, 0.01)));

	return (thread + halo) * step(along, reach);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float torn = clouds(at * 17.0) * 0.6 + clouds(at * 41.0) * 0.4;
	float front = 1.0 - pow(1.0 - min(progress * 1.9, 1.0), 3.0);
	float wave = smoothstep(front - 0.2, front, far) * (1.0 - smoothstep(front, front + 0.03, far));
	float crossed = cut(at, vec2(sin(half_angle), cos(half_angle)), torn)
		+ cut(at, vec2(-sin(half_angle), cos(half_angle)), torn);
	float fades = 1.0 - progress;
	crossed *= cuts;

	float light = crossed * pow(fades, 0.7) + wave * wave_glow * torn * 0.75 * pow(max(1.0 - progress * 1.9, 0.0), 1.4);

	light *= 1.0 - smoothstep(0.86, 1.0, far);
	ALBEDO = mix(power.rgb, vec3(1.0), clamp(crossed - 0.55, 0.0, 0.6)) * glow;
	ALPHA = clamp(light, 0.0, 1.0);
}
