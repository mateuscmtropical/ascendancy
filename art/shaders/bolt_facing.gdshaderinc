// No eixo do raio não existe um azimute único. Usa a direita da câmera no chão,
// ou o eixo X do mundo quando a própria direita aponta na vertical.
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
