shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert, specular_disabled;

// Who dies of a held blow of Eclipse, in two (EmberSplit): two passes through the same skinned
// surface, each with one side of the cut and its own place, turned and moved as one piece. The cut
// is tested in the pose he died in, so its edge never slides over the skin; what is seen inside is
// black, and the black runs from the cut over what is left of him until he is ash.
uniform sampler2D paint : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool painted = false;
uniform float half_sign = 1.0;
instance uniform vec4 cut;
instance uniform float elapsed = 0.0;
// The middle of the body (m) and, for each side, how it is turned (a quaternion) and moved.
instance uniform vec3 middle;
instance uniform vec4 upper_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec3 upper_move = vec3(0.0);
instance uniform vec4 lower_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec3 lower_move = vec3(0.0);
varying float distance_in;
varying vec3 before;


vec3 turned(vec4 by, vec3 spot) {
	return spot + 2.0 * cross(by.xyz, cross(by.xyz, spot) + by.w * spot);
}


void vertex() {
	vec4 turn = half_sign > 0.0 ? upper_turn : lower_turn;

	before = VERTEX;
	distance_in = (dot(cut.xyz, VERTEX) - cut.w) * half_sign;
	VERTEX = turned(turn, VERTEX - middle) + middle + (half_sign > 0.0 ? upper_move : lower_move);
	NORMAL = turned(turn, NORMAL);
}


void fragment() {
	vec4 cloth = texture(paint, UV) * tint;
	float grain = sin(before.x * 21.0 + before.z * 17.0) * 0.5 + sin(before.y * 43.0 + before.x * 9.0) * 0.5;
	// How far the black has run from the cut, and the ash behind it.
	float black = distance_in + grain * 0.035 - 0.05 - max(elapsed - 0.95, 0.0) * 0.7;
	float ash = distance_in + grain * 0.06 - (elapsed - 2.15) * 1.5;

	if (distance_in < 0.0 || cloth.a < 0.4 || ash < 0.0) {
		discard;
	}

	vec3 dye = cloth.rgb * (painted ? COLOR.rgb : vec3(1.0));
	float skin = smoothstep(0.0, 0.05, black);

	// The instant of the blow he is a black shape.
	skin *= smoothstep(0.06, 0.1, elapsed);
	ALBEDO = FRONT_FACING ? mix(vec3(0.004), dye, skin) : vec3(0.0);
	EMISSION = vec3(0.74, 0.72, 0.84) * (
		smoothstep(0.012, 0.0, distance_in) * smoothstep(0.5, 0.1, elapsed) * 0.12 + smoothstep(0.02, 0.0, ash) * step(2.15, elapsed) * 0.3
	);
}
