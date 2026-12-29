shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// What black fire throws off (BlackFire): embers of ash light that climb with it, a hot point in a
// soft halo, drawn out along their flight; one in three is a fleck of soot instead, so that they
// read on the dark and on the light. COLOR comes from its age.

varying float flicker;
varying float lit;


void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 flight = MODEL_MATRIX[1].xyz;
	float long = max(length(flight), 0.0001);
	vec3 side = cross(flight, CAMERA_POSITION_WORLD - centre);

	lit = step(0.34, fract(float(INSTANCE_ID) * 0.618 + 0.1));
	side /= max(length(side), 0.0001);
	flicker = 0.7 + 0.3 * sin(TIME * 21.0 + float(INSTANCE_ID) * 2.4);

	vec2 shape = vec2(UV.x - 0.5, 0.5 - UV.y) * mix(vec2(0.3, 1.5), vec2(1.7, 2.6), lit);

	VERTEX = centre + (side * shape.x + flight / long * shape.y) * long;
}


void fragment() {
	float away = clamp(length(UV * 2.0 - 1.0), 0.0, 1.0);
	float halo = pow(1.0 - away, 3.0) * 0.5;
	float heart = smoothstep(0.32, 0.1, away);
	float fleck = smoothstep(1.0, 0.7, away) * COLOR.a;

	ALBEDO = COLOR.rgb * (halo + heart * 1.6) * flicker * lit * COLOR.a;
	ALPHA = mix(fleck, heart * COLOR.a * 0.5, lit);
}
