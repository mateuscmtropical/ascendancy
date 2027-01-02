shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The air that opens round the burst of the orb (features/combat/arcane_burst.gd), turned to the
// camera: a ring that thins as it grows, two arcs of white light that chase each other round it, and
// a wash of blue inside. It melts into the ground and into whoever stands in it: a hard cut there
// showed that it was a card.

uniform vec3 tint : source_color = vec3(0.3, 0.6, 1.0);
uniform float energy = 2.4;
uniform float cover : hint_range(0.0, 1.0) = 0.35;
// Width of the ring in radii, open and gone.
uniform vec2 width = vec2(0.2, 0.05);
uniform float turns = 0.6;
uniform float ground_fade = 0.6;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

instance uniform float age = 0.0;
// Where the arcs start, in turns.
instance uniform float start = 0.0;


void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size,
			INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float away = length(point);
	float thin = mix(width.x, width.y, sqrt(age));
	float ring = smoothstep(0.96 - thin, 0.96 - thin * 0.2, away) * smoothstep(0.985, 0.96, away);
	float round_it = fract(atan(point.y, point.x) / TAU + start - age * turns);
	// The head of each arc is sharp and its tail long.
	float chase = pow(fract(round_it * 2.0), 3.5);
	float wash = smoothstep(0.3, 0.95, away) * smoothstep(0.98, 0.88, away) * 0.16;
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = VERTEX.z - scene_point.z / scene_point.w;
	float light = (ring * (0.35 + 1.5 * chase) + wash)
			* (1.0 - smoothstep(0.3, 1.0, age))
			* smoothstep(0.0, ground_fade, behind);

	ALBEDO = mix(tint, vec3(0.85, 0.95, 1.0), ring * chase) * energy * light;
	ALPHA = clamp(light * cover, 0.0, 1.0);
}
