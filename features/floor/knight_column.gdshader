shader_type spatial;
// Light that shoots up out of the floor (KnightImpact, KnightRift): a sheet that stands and turns to who looks. White at the
// foot, combed in threads that run up, and thinner and thinner until it is a line and then nothing.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float glow = 3.4;
instance uniform vec4 power : source_color = vec4(0.2, 0.55, 1.0, 1.0);
instance uniform float progress = 0.0;
instance uniform float variety = 0.0;

float grain(float at) {
	return fract(sin(floor(at) * 91.7 + variety * 13.1) * 43758.5453);
}

float hairs(float at) {
	return mix(grain(at), grain(at + 1.0), smoothstep(0.0, 1.0, fract(at)));
}

void vertex() {
	vec2 toward = CAMERA_POSITION_WORLD.xz - MODEL_MATRIX[3].xz;
	vec2 aside = vec2(toward.y, -toward.x) / max(length(toward), 0.001);

	vec3 stands = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz + vec3(aside.x, 0.0, aside.y) * VERTEX.x;

	VERTEX = (VIEW_MATRIX * vec4(stands, 1.0)).xyz;
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = UV.x * 2.0 - 1.0;
	float risen = 1.0 - pow(1.0 - min(progress * 4.5, 1.0), 3.0);
	float left = 1.0 - progress;
	// wide at the foot, a spike at the top
	float width = mix(0.62, 0.05, pow(up, 0.55)) * pow(left, 1.4) + 0.012;
	float side = abs(across) / width;
	float core = exp(-side * side * 3.2);
	float thread = hairs(across * 19.0 / (0.4 + up)) * 0.6 + hairs(across * 47.0 + up * 2.0) * 0.4;
	float runs = hairs(up * 7.0 - TIME * 22.0 + across * 3.0);
	// it lets go before the sheet ends, or its straight side is seen in the dark
	float halo = exp(-abs(across) * 3.4) * 0.28 * left * smoothstep(1.0, 0.35, abs(across));
	float top = 1.0 - smoothstep(risen * 0.45, risen, up);
	float light = (core * (0.55 + 0.75 * thread * runs) + halo) * top * smoothstep(0.0, 0.05, up + 0.02) * pow(left, 0.8);

	// Close to the eye it was a white wall (knight_fire.gdshaderinc).
	light *= smoothstep(0.8, 2.6, length(VERTEX));

	ALBEDO = mix(power.rgb, vec3(1.0), clamp(core * (1.0 - up * 0.8) * left * 1.2 - 0.2, 0.0, 0.9)) * glow;
	ALPHA = clamp(light, 0.0, 1.0);
}
