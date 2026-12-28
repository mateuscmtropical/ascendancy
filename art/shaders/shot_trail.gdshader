shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// The streak behind a shot in flight (ShotStreak), on a cone whose mouth goes ahead: light that is
// full behind the shot and runs out to nothing at the tail, soft at its sides, in moving threads.

uniform vec4 tint : source_color = vec4(1.0, 0.88, 0.66, 0.5);
uniform float energy = 2.6;

varying float along;

void vertex() {
	along = VERTEX.y + 0.5;
}

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float body = pow(facing, 1.6);
	float core = pow(facing, 9.0);
	float threads = 0.72 + 0.28 * sin(UV.x * 37.0 + along * 9.0 + TIME * 38.0);

	ALBEDO = (tint.rgb * body * threads + mix(tint.rgb, vec3(1.0), 0.6) * core * 0.8)
		* pow(along, 1.7) * smoothstep(1.0, 0.93, along) * energy * tint.a;
}
