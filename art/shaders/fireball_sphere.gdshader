shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, specular_disabled;

// The fireball's burst (features/combat/fireball.tscn, Burst/Sphere): a real sphere mesh, so it is
// round from every camera angle, not a camera-facing card. Lumps roll over it in the vertex step
// (sums of sines, no texture); the fire is thickest where the surface faces the camera (the middle
// of the ball reads as the hot core, the limb as the thin rim) and broken by rolling 3D value
// noise (computed here: no texture, no seams, the same in every direction). Life (instance `age`, 0 to 1): white-hot, rolling banded fire, then the fire cools from
// the noise valleys and the rim inward into dark smoke with glowing cracks, and the smoke eats
// itself away. Cel style like the rest of the game's fire: banded ramp, hard cover edge on the
// fire. Fades out near the camera so a close burst never hides the player.

uniform sampler2D fire_ramp : source_color, repeat_disable;
uniform sampler2D smoke_ramp : source_color, repeat_disable;
uniform float fire_energy = 2.2;
uniform float fire_bands = 4.0;
uniform float band_softness : hint_range(0.0, 0.25) = 0.08;
// Heat below this is smoke, above it banded fire.
uniform float fire_cut : hint_range(0.0, 1.0) = 0.2;
// Lumps pushed out along the normal, in sphere radii, and how many per turn; they grow as it cools.
uniform float lump_depth : hint_range(0.0, 0.4) = 0.07;
uniform float cooled_lump_depth : hint_range(0.0, 0.4) = 0.18;
uniform float lump_frequency = 2.4;
uniform float lump_speed = 0.9;
// Noise: cells per sphere radius, upward roll speed (radii per second) and twist (turns per second).
uniform float noise_scale = 2.2;
uniform float roll_speed = 0.35;
uniform float twist_speed = 0.06;
// Smoke: how much the sky light lifts it, and the warm shadow tint (never grey).
uniform float sky_light_share : hint_range(0.0, 1.0) = 0.35;
uniform vec3 shadow_tint : source_color = vec3(0.46, 0.27, 0.4);
// Smoke albedo scale (the shared smoke ramp is made for thin flipbook smoke) and how much it
// covers; its limb is soft, so the cooled ball reads as smoke, not as a boulder.
uniform float smoke_darkness : hint_range(0.0, 1.0) = 0.35;
uniform float smoke_density : hint_range(0.0, 1.0) = 0.85;
uniform float smoke_limb : hint_range(0.01, 1.0) = 0.7;
uniform vec3 crack_color : source_color = vec3(1.0, 0.36, 0.06);
uniform float crack_energy = 2.4;
// Metres over which the ball melts into the ground it sits in, and the camera distance band in
// which it fades (gone nearer than near_fade.x, whole past near_fade.y).
uniform float depth_fade_distance = 0.8;
uniform vec2 near_fade = vec2(3.0, 9.0);
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

// 0 = just burst, 1 = gone (Fireball drives it).
instance uniform float age = 0.0;
// Extra heat on top (the white-hot first instant).
instance uniform float heat_boost = 0.0;

varying vec3 sphere_point;
varying float seed;


float lump_at(vec3 direction, float offset) {
	vec3 wave = sin(direction * lump_frequency * 3.0 + vec3(offset, offset * 1.7, offset * 2.3));

	return (wave.x * wave.y + wave.y * wave.z + wave.z * wave.x) / 3.0;
}


float banded(float value, float bands) {
	float scaled = value * bands;

	return clamp((floor(scaled) + smoothstep(0.5 - band_softness, 0.5 + band_softness, fract(scaled)))
			/ bands, 0.0, 1.0);
}


float hash(vec3 point) {
	point = fract(point * 0.3183099 + 0.1) * 17.0;

	return fract(point.x * point.y * point.z * (point.x + point.y + point.z));
}


// Smooth value noise in 3D (0 to 1): the eight corners of the cell, blended.
float value_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 blend = fract(point);

	blend = blend * blend * (3.0 - 2.0 * blend);

	return mix(
			mix(mix(hash(cell), hash(cell + vec3(1, 0, 0)), blend.x),
					mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), blend.x), blend.y),
			mix(mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), blend.x),
					mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), blend.x), blend.y),
			blend.z);
}


// Three octaves: big billows, smaller rolls on them, fine tongues.
float fire_noise(vec3 point) {
	return value_noise(point) * 0.55 + value_noise(point * 2.03 + 3.1) * 0.3
			+ value_noise(point * 4.01 + 7.7) * 0.15;
}


void vertex() {
	vec3 direction = normalize(VERTEX);
	float depth = mix(lump_depth, cooled_lump_depth, age);

	seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61);
	sphere_point = direction;
	// Two octaves: big rolls plus cauliflower bumps on them.
	float lumps = lump_at(direction, seed * 17.0 + TIME * lump_speed)
			+ 0.5 * lump_at(direction * 2.1, seed * 5.0 - TIME * lump_speed * 1.3);

	VERTEX = direction * (1.0 + depth * lumps);
}


void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float twist = TIME * twist_speed * TAU;
	vec3 turned = vec3(
			sphere_point.x * cos(twist) - sphere_point.z * sin(twist),
			sphere_point.y,
			sphere_point.x * sin(twist) + sphere_point.z * cos(twist));
	vec3 rolled = turned - vec3(0.0, TIME * roll_speed, 0.0) + seed * 5.0;
	// Value noise bunches around 0.5: stretch it back to the full range.
	float noise = clamp(0.5 + (fire_noise(rolled * noise_scale) - 0.5) * 1.8, 0.0, 1.0);
	// The middle of the ball is the thick hot core, the limb the thin rim.
	float thickness = pow(facing, 0.6);
	float cooling = smoothstep(0.1, 0.8, age) * 1.3;
	// Noise leads and the core only leans on it: a strong core term bands into rings.
	float heat = thickness * 0.4 + (noise - 0.5) * 1.8 + 0.1 + heat_boost - cooling;
	float heat_pixel = max(fwidth(heat), 0.002);
	float fire = smoothstep(fire_cut - heat_pixel, fire_cut + heat_pixel, heat);
	// The smoke right at the fire's edge still glows: cracks of embers in the dark shell.
	float crack = (1.0 - fire) * smoothstep(fire_cut - 0.12, fire_cut - 0.02, heat);
	// The smoke eats itself away from the thin rim and the noise valleys inward.
	float erosion = smoothstep(0.35, 1.0, age);
	// Solid while it burns: holes only open once the fire breaks.
	float solid = 1.0 - smoothstep(0.25, 0.5, age);
	float cover_value = (noise - 0.5) * 1.6 + thickness * 0.4 + 0.3 + solid - erosion * 1.4;
	float cover_pixel = max(fwidth(cover_value), 0.002);
	// Fire has a hard cel edge; smoke is soft, thinner at the limb, and breaks into puffs.
	float hard_cover = smoothstep(-cover_pixel, cover_pixel, cover_value);
	float soft_cover = smoothstep(-0.2, 0.3, cover_value)
			* mix(smoke_density * smoothstep(0.0, smoke_limb, facing), 1.0, solid);
	float cover = mix(soft_cover, hard_cover, fire);
	vec3 flame = texture(fire_ramp, vec2(clamp(banded(clamp(heat, 0.0, 1.0), fire_bands), 0.12, 1.0), 0.5)).rgb;
	vec3 smoke = texture(smoke_ramp, vec2(age, 0.5)).rgb;
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + VERTEX.z;
	float alpha = cover
			* smoothstep(0.0, depth_fade_distance, behind)
			* smoothstep(near_fade.x, near_fade.y, -VERTEX.z);

	if (alpha <= 0.001) {
		discard;
	}

	ALBEDO = smoke * smoke_darkness * (1.0 - fire);
	EMISSION = flame * fire * fire_energy + crack_color * crack * crack_energy;
	AO = sky_light_share;
	ALPHA = alpha;
}


void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;

	// Smooth, not banded: banded light on a lumpy ball reads as a rock.
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(shadow_tint * 0.35, vec3(1.0), facing) / PI;
}
