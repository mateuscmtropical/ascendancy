shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

// The fireball's burst (features/combat/fireball.tscn, Burst/Sphere): a real sphere mesh, so it is
// round from every camera angle, not a camera-facing card. Lumps roll over it in the vertex step
// (sums of sines, no texture); the fire is thickest where the surface faces the camera (the middle
// of the ball reads as the hot core, the limb as the thin rim) and broken by rolling 3D value
// noise (computed here: no texture, no seams, the same in every direction), warped by sines so it
// boils instead of only sliding. The outline is broken twice: the vertices are pushed out by the
// same noise, and the thin limb is bitten into tongues where the noise is low. Life (instance
// `age`, 0 to 1): white-hot, rolling fire (hot core, cooler rim), then the fire cools from the rim
// and the noise valleys inward into dark smoke with glowing cracks; the bottom of the smoke goes
// first, so what is left rises as a cap. Near the camera the ball is eaten into holes (never faded
// into tinted glass), so a close burst never hides the player; then the inside of the far half is
// drawn too (back faces, only while the ball is that close), so the fire still surrounds the hole.

uniform sampler2D fire_ramp : source_color, repeat_disable;
uniform sampler2D smoke_ramp : source_color, repeat_disable;
uniform float fire_energy = 2.2;
uniform float fire_bands = 5.0;
uniform float band_softness : hint_range(0.0, 0.25) = 0.18;
// Heat below this is smoke, above it banded fire.
uniform float fire_cut : hint_range(0.0, 1.0) = 0.2;
// Life share over which the last fire goes out (start, end).
uniform vec2 fire_out_age = vec2(0.42, 0.55);
// Life share over which the ember cracks in the smoke go out (start, end): a little after the fire,
// well before the smoke is gone, so no glowing lump is left floating in it.
uniform vec2 ember_out_age = vec2(0.5, 0.68);
// While the ball breaks up (life share start, end) its top cools first, by up to this much heat per
// radius above the line half a radius under the middle: the last fire sits at the foot of the
// smoke, not as a tongue floating in the middle of the grey shell.
uniform vec2 top_cool_age = vec2(0.3, 0.5);
uniform float top_cooling = 1.0;
// Lumps pushed out along the normal, in sphere radii (they grow as it cools), and their noise cells
// per radius.
uniform float lump_depth : hint_range(0.0, 0.6) = 0.22;
uniform float cooled_lump_depth : hint_range(0.0, 0.6) = 0.3;
uniform float lump_scale = 1.0;
// Mean outward push of the lumps, in lump depths.
uniform float lump_bias = 0.0;
// How far the sine warp pushes the noise (radii) and how fast it boils (radians per second).
uniform float boil_depth = 0.3;
uniform float boil_speed = 2.8;
// Limb share bitten into tongues, and how deep.
uniform float tongue_limb : hint_range(0.0, 1.0) = 0.45;
uniform float tongue_bite = 2.6;
// Noise: cells per sphere radius, upward roll speed (radii per second) and twist (turns per second).
uniform float noise_scale = 2.2;
uniform float roll_speed = 0.9;
uniform float twist_speed = 0.06;
// Smoke: how much the sky light lifts it, and the warm shadow tint (never grey).
uniform float sky_light_share : hint_range(0.0, 1.0) = 0.35;
uniform vec3 shadow_tint : source_color = vec3(0.46, 0.27, 0.4);
// The warmth the fire leaves on the shell it has just gone out of, from inside: the burst's own lamp
// sits in the middle of the ball, so light() only ever sees the back of it. It dies with that lamp
// (Fireball._shape_sphere).
uniform vec3 own_glow = vec3(1.5, 0.12, 0.04);
// The most one lamp adds: a brazier swallowed by the ball burned a white spot on the smoke.
uniform float most_lamp = 2.0;
// Smoke albedo scale (the shared smoke ramp is made for thin flipbook smoke) and how much it
// covers; its limb is soft, so the cooled ball reads as smoke, not as a boulder.
uniform float smoke_darkness : hint_range(0.0, 1.0) = 0.35;
uniform float smoke_density : hint_range(0.0, 1.0) = 0.75;
uniform float smoke_limb : hint_range(0.01, 1.0) = 0.7;
uniform vec3 crack_color : source_color = vec3(1.0, 0.36, 0.06);
uniform float crack_energy = 3.5;
// With the camera inside the ball, the far wall is filled with this much fire haze while it burns.
uniform float inside_haze : hint_range(0.0, 1.0) = 0.55;
// Metres over which the ball melts into the ground it sits in, and the camera distance band in
// which it is eaten away (gone nearer than near_fade.x, whole past near_fade.y). Limb share
// softened so the mesh's polygon outline never shows.
uniform float depth_fade_distance = 0.8;
uniform vec2 near_fade = vec2(3.5, 7.0);
uniform float soft_limb : hint_range(0.0, 0.5) = 0.18;
uniform float back_holes = 0.9;
// In a closed hall (instance `indoors`): the eye is opened wider there (KeepGloom.BRIGHTNESS), so the
// fire gives this share of its light, or it burns out to a flat yellow; and what it has gone out of
// keeps smoke only this far (in heat) from the flames.
uniform float hall_fire_share : hint_range(0.0, 1.0) = 0.62;
uniform float hall_soot_band : hint_range(0.01, 1.0) = 0.3;
// How hard the eye's nearness eats the shell there: nothing of it is left where it would have to be
// tinted glass (near under 0.25), which is where the hero stands.
uniform float hall_near_bite = 3.4;
// The heat the flames need there by the end of fire_out_age: the last fire shrinks into its hottest
// lumps, always opaque. Paling all at once, as it does against the sky, it was a sheet of orange
// glass across the whole screen for a camera caught inside the ball.
uniform float hall_last_heat : hint_range(0.0, 1.0) = 0.45;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

// 0 = just burst, 1 = gone (Fireball drives it).
instance uniform float age = 0.0;
// Extra heat on top (the white-hot first instant).
instance uniform float heat_boost = 0.0;
instance uniform float blue_heat = 0.0;
// 1 in a closed hall: the shell opens where its fire goes out and shows the far wall still burning.
// Out in the open the cooled shell reads as smoke against the sky; against a wall it was a smooth
// wine-red bubble.
instance uniform float indoors = 0.0;

varying vec3 sphere_point;
varying float seed;


// The fire past the classic full charge (Fireball.blue_heat_for): the same flame at the hotter end,
// violet on the way and blue-white at the top.
vec3 bluer(vec3 flame, float share) {
	float light = clamp(dot(flame, vec3(0.35, 0.5, 0.15)), 0.0, 1.0);
	vec3 blue = mix(mix(vec3(0.03, 0.05, 0.5), vec3(0.12, 0.4, 1.0), smoothstep(0.0, 0.45, light)),
			vec3(0.85, 0.95, 1.0), smoothstep(0.45, 0.85, light));

	return mix(flame, blue, share);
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


// Four octaves: big billows, smaller rolls on them, tongues, fine veins.
float fire_noise(vec3 point) {
	return (value_noise(point) * 0.55 + value_noise(point * 2.03 + 3.1) * 0.3
			+ value_noise(point * 4.01 + 7.7) * 0.15 + value_noise(point * 8.13 + 1.9) * 0.1) / 1.1;
}


// The surface point as the fire sees it: turned, rolled upward and warped so the noise boils.
vec3 flowing(vec3 point) {
	float twist = TIME * twist_speed * TAU;
	vec3 turned = vec3(
			point.x * cos(twist) - point.z * sin(twist),
			point.y,
			point.x * sin(twist) + point.z * cos(twist));
	vec3 rolled = turned - vec3(0.0, TIME * roll_speed, 0.0) + seed * 5.0;

	return rolled + boil_depth * sin(rolled.zxy * 3.0 + TIME * boil_speed);
}


void vertex() {
	vec3 direction = normalize(VERTEX);
	float depth = mix(lump_depth, cooled_lump_depth, age);

	seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61);
	sphere_point = direction;
	// Biased outward: the tongues and the soft limb eat into the outline, and the ball must still
	// read as its full size (9 m at full charge) against the ruler.
	VERTEX = direction
			* (1.0 + depth * ((fire_noise(flowing(direction) * lump_scale) - 0.5) * 2.2 + lump_bias));
}


void fragment() {
	if (!FRONT_FACING) {
		float centre_depth = -(VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;

		if (centre_depth - length(MODEL_MATRIX[0].xyz) > near_fade.y && indoors < 0.5) {
			discard;
		}
	}

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Value noise bunches around 0.5: stretch it back to the full range.
	float noise = clamp(0.5 + (fire_noise(flowing(sphere_point) * noise_scale) - 0.5) * 1.8, 0.0, 1.0);
	// The middle of the ball is the thick hot core, the limb the thin rim.
	float thickness = pow(facing, 0.6);
	// The rim cools first, the core last.
	float cooling = smoothstep(0.1, 0.6, age) * (2.2 - thickness)
			+ smoothstep(top_cool_age.x, top_cool_age.y, age)
			* clamp(sphere_point.y + 0.5, 0.0, 1.5) * top_cooling;
	// The core is hot and solid (noise only ripples it); toward the rim the noise takes over and
	// soot shows: no dark holes in the middle of the ball.
	float heat = thickness * 0.75 + (noise - 0.5) * 1.6 * (1.15 - thickness * 0.5) + heat_boost
			- cooling;
	float heat_pixel = max(fwidth(heat), 0.002);
	// Past fire_out_age no patch of fire is left floating in the smoke.
	float going_out = smoothstep(fire_out_age.x, fire_out_age.y, age);
	float cut = fire_cut + going_out * hall_last_heat * indoors;
	float burning = smoothstep(cut - heat_pixel, cut + heat_pixel, heat);
	float fire = burning * (1.0 - going_out * (1.0 - indoors));
	// The smoke right at the fire's edge still glows: cracks of embers in the dark shell. Only at the
	// edge (fire that went out turns to smoke, not to a lump of cracks), and they die after the fire:
	// the hottest lumps are also the last smoke left, and they kept glowing until the very end.
	float crack = (1.0 - burning) * smoothstep(cut - 0.2, cut - 0.02, heat)
			* (1.0 - smoothstep(ember_out_age.x, ember_out_age.y, age));
	// The smoke eats itself away from the thin rim and the noise valleys inward.
	float erosion = smoothstep(0.3, 0.8, age);
	// Solid while it burns: holes only open once the fire breaks.
	float solid = 1.0 - smoothstep(0.25, 0.5, age);
	// The bottom of the smoke goes first: what is left rises as a cap.
	float bottom = max(-sphere_point.y, 0.0) * smoothstep(0.3, 0.7, age) * 1.4;
	// Tongues: the thin limb is bitten where the noise is low, so the outline is never smooth.
	float tongues = (1.0 - smoothstep(0.0, tongue_limb, facing)) * (1.0 - noise) * tongue_bite;
	float near = smoothstep(near_fade.x, near_fade.y, -VERTEX.z);
	float cover_value = (noise - 0.5) * 1.6 + thickness * 0.4 + 0.3 + solid - erosion * 1.4
			- bottom - tongues - (1.0 - near) * mix(2.4, hall_near_bite, indoors)
			// The far half (drawn only up close) is holed more, so what burns inside shows through.
			- (FRONT_FACING ? 0.0 : back_holes);
	float cover_pixel = max(fwidth(cover_value), 0.002);
	// Fire has a hard cel edge; smoke is soft, thinner at the limb, and breaks into puffs.
	float hard_cover = smoothstep(-cover_pixel, cover_pixel, cover_value);
	float soft_cover = smoothstep(-0.2, 0.3, cover_value)
			* mix(smoke_density * smoothstep(0.0, smoke_limb, facing), 1.0, solid);
	float soot = smoothstep(cut - hall_soot_band, cut, heat)
			* (1.0 - smoothstep(fire_out_age.x, ember_out_age.y, age));
	soft_cover *= mix(1.0, soot, indoors);
	// The far half (only drawn up close) shows fire alone: its smoke would be a grey sheet over all.
	float cover = FRONT_FACING ? mix(soft_cover, hard_cover, fire) : hard_cover * fire;
	float centre_distance = length((VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz);
	// Camera inside the ball: the far wall glows with haze between the flames, so it reads as a
	// volume of fire around the player, not an empty shell. Not in a hall, which has walls of its
	// own behind the flames: there the haze was the same orange glass.
	float haze = FRONT_FACING || centre_distance > length(MODEL_MATRIX[0].xyz) * 1.05
			? 0.0 : inside_haze * (1.0 - smoothstep(0.25, 0.5, age)) * (1.0 - indoors);
	vec3 flame = texture(fire_ramp, vec2(clamp(banded(clamp(heat, 0.0, 1.0), fire_bands), 0.12, 1.0), 0.5)).rgb;
	vec3 crack_glow = bluer(crack_color, blue_heat);
	vec3 smoke = texture(smoke_ramp, vec2(age, 0.5)).rgb;
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + VERTEX.z;
	float alpha = max(cover, haze)
			* smoothstep(0.0, depth_fade_distance, behind)
			* smoothstep(0.0, soft_limb, facing)
			* smoothstep(0.0, 0.25, near);

	if (alpha <= 0.001) {
		discard;
	}

	ALBEDO = smoke * smoke_darkness * (1.0 - fire);
	EMISSION = (bluer(flame, blue_heat) * fire * fire_energy + crack_glow * crack * crack_energy
			+ crack_glow * haze * (1.0 - fire) * fire_energy) * mix(1.0, hall_fire_share, indoors)
			+ ALBEDO * own_glow * (1.0 - smoothstep(0.1, 0.7, age));
	AO = sky_light_share;
	ALPHA = alpha;
}


void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	// The side away from the sun is tinted in its shade too; a lamp tints only what it reaches. Without
	// this every window, chandelier and brazier of a hall added the whole tint, however far it was,
	// and the cooled ball was a flat pink dome.
	float reach = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	// Smooth, not banded: banded light on a lumpy ball reads as a rock.
	vec3 lit = LIGHT_COLOR * mix(shadow_tint * 0.35 * reach, vec3(1.0), facing) / PI;
	float brightest = max(max(lit.r, lit.g), max(lit.b, 0.001));

	DIFFUSE_LIGHT += LIGHT_IS_DIRECTIONAL ? lit : lit * min(most_lamp / brightest, 1.0);
}
