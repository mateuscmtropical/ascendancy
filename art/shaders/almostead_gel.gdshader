shader_type spatial;
// The jelly the great slimes pour their villages from (Almostead): clear enough in the middle to see
// what is inside, thick and bright at the edges, with slime running slowly down and bubbles rising.
// At night the light it took in by day comes out. The living slimes have their own look.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 thin : source_color = vec3(0.62, 1.0, 0.36);
uniform float clear_share : hint_range(0.0, 1.0) = 0.42;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Projected from the side the surface faces: no seams.
float cloud(vec3 at, vec3 way) {
	vec3 share = pow(abs(way), vec3(3.0));

	share /= share.x + share.y + share.z;

	return texture(noise, at.zy).r * share.x + texture(noise, at.xz).r * share.y
		+ texture(noise, at.xy).r * share.z;
}

void fragment() {
	vec3 way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float run = cloud(spot * vec3(0.42, 0.13, 0.42) + vec3(0.0, TIME * 0.012, 0.0), way);
	float froth = cloud(spot * 0.9 - vec3(0.0, TIME * 0.03, 0.0), way);
	float facing = clamp(dot(normalize(NORMAL + (run - 0.5) * 0.3), VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 1.6);
	float bubble = smoothstep(0.68, 0.74, froth) * facing;

	ALBEDO = mix(COLOR.rgb * COLOR.rgb * (0.45 + 0.75 * run), thin, edge * 0.4 + bubble * 0.2) * 0.8;
	ROUGHNESS = 0.07 + 0.2 * froth;
	SPECULAR = 0.75;
	EMISSION = COLOR.rgb * 0.05 + thin * (edge * 0.12 + bubble * 0.07);
	ALPHA = clamp(mix(1.0 - clear_share, 0.94, edge) + (run - 0.5) * 0.25 + bubble * 0.2, 0.0, 1.0);
}
