// The vertical bolt has no unique azimuth when the viewer is on its axis. Use the camera's
// horizontal right in that case (or world X if the right vector is vertical).
vec3 bolt_side(vec3 to_camera, vec3 camera_right) {
	vec3 side = vec3(to_camera.z, 0.0, -to_camera.x);

	if (dot(side, side) < 1e-8) {
		side = vec3(camera_right.x, 0.0, camera_right.z);
		if (dot(side, side) < 1e-8) {
			return vec3(1.0, 0.0, 0.0);
		}
	}
	return normalize(side);
}
