shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The ice of FrostSpell (FrostSpike): deep blue at the foot, pale at the tips, white along the edges
// seen from the side, veins inside. Lit by the place, with a little light of its own so it still
// reads at night. Solid (no transparency): cheap and it never sorts wrong.

instance uniform float melted : hint_range(0.0, 1.0) = 0.0;
uniform vec3 deep_color : source_color = vec3(0.1, 0.34, 0.62);
uniform vec3 pale_color : source_color = vec3(0.66, 0.9, 1.0);
uniform vec3 rim_color : source_color = vec3(0.75, 0.95, 1.0);
uniform float glow = 0.55;

varying vec3 spot;


void vertex() {
	spot = VERTEX;
}


void fragment() {
	float high = clamp(UV.y, 0.0, 1.0);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float veins = smoothstep(0.86, 1.0, abs(sin(spot.x * 21.0 + spot.y * 9.0 + sin(spot.z * 17.0) * 2.0)));
	vec3 ice = mix(deep_color, pale_color, smoothstep(0.1, 0.95, high));

	ALBEDO = mix(ice, vec3(1.0), clamp(veins * 0.35 + rim * 0.4 + melted * 0.3, 0.0, 1.0));
	ROUGHNESS = 0.18;
	SPECULAR = 0.7;
	EMISSION = (ice * 0.35 + rim_color * rim) * glow * (1.0 - melted);
}
