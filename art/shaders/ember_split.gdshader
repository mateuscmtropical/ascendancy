shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert, specular_disabled;

// Two passes through the same skinned surface. Test the rest of the cut in world
// metres before moving each half, so the edges never slide across the texture.
uniform sampler2D paint : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool painted = false;
uniform float half_sign = 1.0;
instance uniform vec4 cut;
instance uniform float elapsed = 0.0;
varying float distance_in;
varying vec3 before;

void vertex() {
	before = VERTEX;
	distance_in = (dot(cut.xyz, VERTEX) - cut.w) * half_sign;
	float t = max(elapsed - 0.065, 0.0);
	float travel = 1.0 - exp(-4.0 * t);
	vec3 away = cut.xyz * half_sign;
	// Bottom half stays grounded, top half slips sideways.
	vec3 slip = vec3(0.52, 0.0, 0.2) * max(away.y, 0.0);
	VERTEX += (away * vec3(0.49, 0.34, 0.49) + slip) * travel;
	VERTEX.y += max(away.y, 0.0) * 0.34 * travel + 0.58 * t - 1.3 * t * t;
}

void fragment() {
	float ash = sin(before.x * 21.0 + before.z * 17.0) * 0.07 + sin(before.y * 43.0) * 0.045;
	float remaining = 1.0 - smoothstep(0.41, 1.16, elapsed + ash);
	vec4 cloth = texture(paint, UV) * tint;
	if (distance_in < 0.0 || cloth.a < 0.4 || remaining < 0.01) {
		discard;
	}
	float seam = 1.0 - smoothstep(0.0, 0.045 + 0.04 * elapsed, distance_in);
	vec3 ink = vec3(0.008, 0.001, 0.016);
	vec3 dye = cloth.rgb * (painted ? COLOR.rgb : vec3(1.0));
	ALBEDO = FRONT_FACING ? mix(ink, dye, remaining) : ink;
	// The flesh chars to ink and only the front of the burn glows: all of it lit was a pink ghost.
	float front = smoothstep(0.0, 0.05, remaining) * smoothstep(0.16, 0.05, remaining);
	EMISSION = vec3(0.6, 0.14, 1.9) * (seam * remaining + front);
	EMISSION += vec3(1.0) * (1.0 - smoothstep(0.0, 0.07, elapsed));
}
