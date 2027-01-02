shader_type spatial;
// A névoa que fecha a luta do chefe: duas camadas de fiapos subindo devagar, densa embaixo e
// sumindo no alto. O anel (door 0) é mais fraco de perto, para não tapar a luta. A cortina de uma
// porta (door 1) é mais fechada, acende no pé, some para as beiras e onde encosta na pedra.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 deep_color : source_color = vec3(0.62, 0.66, 0.74);
uniform vec3 bright_color : source_color = vec3(1.0, 0.93, 0.74);
uniform vec3 ember_color : source_color = vec3(1.0, 0.72, 0.34);
// A névoa não recebe luz: numa sala escura, quem a põe escurece ela aqui (BossRoom.mist).
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float around = 18.0;
uniform vec2 near = vec2(1.0, 7.0);
uniform float door = 0.0;

varying float view_distance;

void vertex() {
	view_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	// A cortina ondula de leve; o anel fica como sempre foi.
	float ripple = door * 0.05 * sin(UV.y * 7.0 - TIME * 1.1 + UV.x * 9.0);
	vec2 spot = vec2((UV.x + ripple) * around, UV.y * 1.2);
	float slow = texture(wisps, spot * vec2(0.22, 0.35) + vec2(TIME * 0.008, TIME * 0.035)).r;
	float fast = texture(wisps, spot * vec2(0.5, 0.55) - vec2(TIME * 0.013, -TIME * 0.07)).r;
	float body = smoothstep(0.25, 0.85, slow * 0.65 + fast * 0.5);
	float lift = smoothstep(0.0, 0.75, UV.y);
	float close = smoothstep(near.x, near.y, view_distance);
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float touch = smoothstep(0.0, 0.9, VERTEX.z - behind.z / behind.w);
	float foot = pow(clamp(UV.y, 0.0, 1.0), 6.0);
	float threads = pow(clamp(body, 0.0, 1.0), 2.5);
	vec3 ring_color = mix(deep_color, bright_color, body * lift);
	vec3 door_color = mix(ring_color, ember_color * 1.6, foot * 0.7) + bright_color * threads * 0.35;
	float ring_alpha = clamp(body * lift * 0.75 + lift * lift * 0.25, 0.0, 0.85);
	float door_alpha = clamp(0.3 + body * 0.75 + foot * 0.3, 0.0, 0.94);

	door_alpha *= smoothstep(0.0, 0.3, UV.y) * touch;
	ALBEDO = mix(ring_color, door_color, door) * tint;
	ALPHA = clamp(mix(ring_alpha, door_alpha, door), 0.0, 1.0) * close * strength;
}
