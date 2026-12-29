shader_type spatial;
// The dust the forsworn knight throws up (KnightDust): torn mist that faces the eye, cold as his hall,
// wide and low, eaten from its edges as it thins. No picture: each cloud is its own piece of noise.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 shade : source_color = vec4(0.09, 0.09, 0.15, 1.0);
uniform vec4 lit : source_color = vec4(0.36, 0.38, 0.52, 1.0);
// The sides of a cloud: how much wider than tall.
uniform float width = 2.1;
uniform float melt = 0.4;

varying flat float seed;
varying flat float age;

float grain(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float clouds(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, at - cell);
	float near = mix(grain(cell), grain(cell + vec2(1.0, 0.0)), part.x);
	float far = mix(grain(cell + vec2(0.0, 1.0)), grain(cell + 1.0), part.x);

	return mix(near, far, part.y);
}

float torn(vec2 at) {
	return clouds(at) * 0.5 + clouds(at * 2.1 + 5.3) * 0.27 + clouds(at * 4.3 + 1.7) * 0.15
		+ clouds(at * 8.9 + 3.1) * 0.08;
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);

	seed = fract(INSTANCE_CUSTOM.x * 7.31) * 40.0;
	age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	VERTEX = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * VERTEX.x * size * width
		+ INV_VIEW_MATRIX[1].xyz * VERTEX.y * size;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	// the cloud rolls over itself: what is above goes one way, what is below the other
	vec2 place = at * vec2(2.4, 1.7) + vec2(seed + at.y * age * 1.2, seed * 0.37 + age * 0.7);
	float body = torn(place);
	float round_shape = 1.0 - smoothstep(0.1, 1.0, length(at));
	float thick = smoothstep(0.0, 0.34, round_shape * 0.95 + body - 0.78 - age * 0.22);
	// light from above: thinner a little higher up means lit
	float above = torn(place - vec2(0.12, 0.34));
	float light = clamp(0.45 + (body - above) * 1.7 - at.y * 0.3, 0.0, 1.0);
	// it stands in the floor, not on it: the foot melts away before the ground cuts it
	float foot = 1.0 - smoothstep(-0.3, 0.34, at.y + (body - 0.5) * 0.5);
	float behind = texture(depth_texture, SCREEN_UV).x;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, behind, 1.0);

	ALBEDO = mix(shade.rgb, lit.rgb, light) * COLOR.rgb;
	ALPHA = thick * foot * COLOR.a * smoothstep(0.0, melt, VERTEX.z - seen.z / seen.w);
}
