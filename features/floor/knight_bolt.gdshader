shader_type spatial;
// The lightning of the forsworn knight (KnightBolt between two places, KnightThread behind the point of his sword): broken
// ribbons that open towards the camera, white in the middle and of his colour around it. NORMAL is the way of the ribbon at
// that place, UV.x its side, UV.y how far along it goes (0 root, 1 end), UV2.x its share of the width, UV2.y whether it comes
// to a point at its root too, COLOR.a its strength.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float glow = 3.6;
// The halo is this many times as wide as the core.
uniform float halo = 7.0;
// Never thinner than this, as a share of how far it is.
uniform float thinnest = 0.0009;
instance uniform vec4 power : source_color = vec4(0.68, 0.26, 1.0, 1.0);
instance uniform float width = 0.05;
instance uniform float strength = 1.0;
// How much of it has come out, from the root.
instance uniform float drawn = 1.0;

varying float bright;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 toward_camera = CAMERA_POSITION_WORLD - world;
	float points = mix(1.0, smoothstep(0.0, 0.05, UV.y), UV2.y) * min((1.0 - UV.y) / 0.07, 1.0);
	float wide = width * UV2.x * (1.0 - 0.5 * UV.y) * points;
	float least = length(toward_camera) * thinnest;

	// what is too thin to be seen is wider and fainter
	bright = COLOR.a * min(wide / least, 1.0);
	world += normalize(cross(along, toward_camera) + vec3(0.0, 1e-5, 0.0)) * (UV.x - 0.5) * max(wide, least) * halo;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(toward_camera, 0.0)).xyz);
}

void fragment() {
	// max: with MSAA the UV goes past the edge
	float middle = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);
	float core = smoothstep(1.0 - 1.7 / halo, 1.0 - 0.5 / halo, middle);
	float around = pow(middle, 2.6);
	float is_out = step(UV.y, drawn);

	ALBEDO = (mix(power.rgb, vec3(1.0), 0.82) * core + power.rgb * around * 0.5) * glow * strength * bright * is_out;
}
