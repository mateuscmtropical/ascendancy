// The window in black fire over who carries it: what burns between the eye and the body thins out
// there, whatever the camera, so the figure and the blow are read through it. spot and the body
// are in view space; body.w is how much of it opens.
float black_window(vec3 spot, vec4 body, mat4 view) {
	vec3 middle = (view * vec4(body.xyz + vec3(0.0, 1.0, 0.0), 1.0)).xyz;
	vec3 up = view[1].xyz;
	vec3 apart = spot * (middle.z / min(spot.z, -0.01)) - middle;
	float along = dot(apart, up);
	float across = length(apart - up * along);
	float inside = 1.0 - smoothstep(0.24, 0.52, length(vec2(across, max(abs(along) - 0.62, 0.0))));

	return 1.0 - inside * smoothstep(-0.12, 0.12, spot.z - middle.z) * body.w;
}
