shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, fog_disabled;

// X spans the blade, Z follows the blow. The arc at the front fans out, leaving
// strips of fire torn off the trailing edge. Two fins share the same shader.
instance uniform float age = 0.0;
instance uniform float stroke = 1.0;
instance uniform float fin = 0.0;
varying float along;
varying float across;

void vertex() {
	float t = UV.y;
	float side = UV.x * 2.0 - 1.0;
	float forward = t;
	float width = side;
	float bulge = 1.0 - side * side;
	float wave = sin(13.0 * t - age * 9.0);
	float lift = 0.0;
	if (stroke < 1.5) {
		width *= (0.4 + 0.6 * sin(t * 2.9)) * (1.0 - smoothstep(0.84, 1.0, t));
		lift = sin(t * 14.0 - age * 13.0 + fin * 3.14) * 0.19;
	} else if (stroke < 2.5) {
		forward = (0.02 + 0.98 * t) * (0.85 + bulge * 0.15);
		width *= 0.37 + 0.63 * smoothstep(0.0, 0.28, t);
		lift = 0.15 * wave + side * 0.09 + fin * 0.12;
	} else {
		width *= 0.66 + 0.34 * sin(t * 3.14);
		lift = 0.16 * wave;
	}
	VERTEX = vec3(width * 0.5, lift, forward);
	along = t;
	across = side;
}

void fragment() {
	float wave = 22.0 * along + 5.0 * across - age * 20.0;
	float wind = sin(wave) * 0.52 + 0.28 * sin(2.4 * wave + across * 14.0)
		+ 0.2 * cos(4.1 * wave + across * 30.0);
	float edge = abs(across) - 0.18 * wind;
	float ridge = 1.0 - edge;
	float shred = 0.17 * wind + 0.36 * sin(across * 17.0 + age * 8.0);
	float front = 1.0 - along;
	float wake = edge * 0.57 + 0.47 * front + 0.24 * shred;
	if (stroke > 1.5 && stroke < 2.5) {
		// Crescent, concave towards the caster.
		front = 0.03 + age * 1.78 - along;
		wake = abs(front) * 3.1 + edge * edge * 0.85 + 0.3 * shred;
	} else if (stroke > 2.5 && fin < 0.5) {
		wake = edge * 0.82 + 0.28 * shred + 0.07 * along;
	}
	float eaten = smoothstep(0.21, 0.95, age) * (1.04 + 0.35 * shred);
	float ink = 1.0 - wake - eaten;
	if (ink < 0.0 || edge > 1.0 || (fin > 0.5 && abs(across) < 0.17 && stroke > 1.5)) {
		discard;
	}
	float rim = 1.0 - smoothstep(0.0, 0.13, min(ink, ridge));
	float filament = smoothstep(0.95, 1.0, sin(wave + across * 7.0)) * 0.28;
	float flash = 1.0 - smoothstep(0.0, 0.042, abs(front));
	vec3 violet = vec3(0.26, 0.018, 0.64);
	vec3 hot = vec3(3.4, 0.8, 1.9);
	ALBEDO = vec3(0.001, 0.0, 0.004) + violet * (rim + filament) + hot * (rim * rim + flash);
}
