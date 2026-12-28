shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, world_vertex_coords;

// An ember of black fire (BlackFire): a round point of light with a soft halo, a little drawn out
// along its flight, that flickers as it cools. COLOR comes from its age.

varying float flicker;


void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 flight = MODEL_MATRIX[1].xyz;
	float long = max(length(flight), 0.0001);
	vec3 side = cross(flight, CAMERA_POSITION_WORLD - centre);

	side /= max(length(side), 0.0001);
	flicker = 0.65 + 0.35 * sin(TIME * 23.0 + float(INSTANCE_ID) * 2.4);
	VERTEX = centre + (side * (UV.x - 0.5) + flight / long * (0.5 - UV.y) * 1.7) * long;
}


void fragment() {
	float away = clamp(length(UV * 2.0 - 1.0), 0.0, 1.0);
	float halo = (1.0 - away) * (1.0 - away) * 0.5;
	float heart = smoothstep(0.34, 0.12, away);

	ALBEDO = (COLOR.rgb * halo + mix(COLOR.rgb, vec3(1.5, 1.2, 1.7), 0.45) * heart) * flicker;
	ALPHA = COLOR.a;
}
