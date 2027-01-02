shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The burst of the living mage's orb (features/combat/arcane_burst.gd): a real sphere, as the
// fireball's (fireball_sphere), but of light, so it never cools into smoke. It opens white, boils in
// bands of ice, blue and violet, and then tears: holes open in it from the foot up, every torn edge
// burns white, and the shreds stretch and climb as tongues until none is left. The far half shows
// through the holes, so it is hollow light and not a painted ball.

uniform sampler2D fire_ramp : source_color, repeat_disable;
uniform float energy = 1.5;
// How much brighter than that the first instant and the torn edges burn, and how much heat it loses
// once it is open: hotter than this the blue never showed, and it was a white disc.
uniform float flare = 1.0;
uniform float cooling = 0.1;
uniform float bands = 5.0;
uniform float band_softness : hint_range(0.0, 0.25) = 0.16;
// Cells of noise in a radius, how fast the fire climbs (radii per second) and how fast it boils.
uniform float noise_scale = 1.8;
uniform float climb = 1.5;
uniform float boil = 6.0;
// Lumps of the surface, in radii: whole and torn; and how far the crown is drawn up as it tears.
uniform vec2 lumps = vec2(0.24, 0.5);
uniform float crown = 0.55;
// Share of its life at which it begins to tear, and how wide the lit edge is.
uniform float tears_at : hint_range(0.0, 1.0) = 0.2;
uniform float edge_width = 0.16;
// How much of what is behind it hides, whole.
uniform float cover : hint_range(0.0, 1.0) = 0.85;
uniform float far_side : hint_range(0.0, 1.0) = 0.5;
// Metres over which it melts into the ground, and the band in which it goes near the camera.
uniform float ground_fade = 0.22;
uniform vec2 near_fade = vec2(0.9, 1.8);
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

// 0 = just burst, 1 = gone (ArcaneBurst drives it).
instance uniform float age = 0.0;
// Extra heat on top: the white of the first instant.
instance uniform float heat_boost = 0.0;

varying vec3 sphere_point;
varying float seed;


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


float fire_noise(vec3 point) {
	return value_noise(point) * 0.56 + value_noise(point * 2.03 + 3.1) * 0.29
			+ value_noise(point * 4.01 + 7.7) * 0.15;
}


float torn() {
	return smoothstep(tears_at, 1.0, age);
}


// The surface as the fire sees it: it climbs, boils, and is drawn out into tongues as it tears.
vec3 flowing(vec3 point) {
	vec3 drawn = vec3(point.x, point.y * mix(1.0, 0.4, torn()), point.z);
	vec3 risen = drawn - vec3(0.0, TIME * climb, 0.0) + seed * 5.0;

	return risen + 0.3 * sin(risen.zxy * 3.0 + TIME * boil);
}


float banded(float value) {
	float scaled = value * bands;

	return clamp((floor(scaled) + smoothstep(0.5 - band_softness, 0.5 + band_softness, fract(scaled)))
			/ bands, 0.0, 1.0);
}


void vertex() {
	vec3 direction = normalize(VERTEX);
	float depth = mix(lumps.x, lumps.y, torn());

	seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61 + MODEL_MATRIX[3].y * 0.23);
	sphere_point = direction;
	VERTEX = direction * (1.0 + depth * (fire_noise(flowing(direction)) - 0.5) * 2.2);
	VERTEX.y += max(direction.y, 0.0) * crown * torn();
}


void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float thick = pow(facing, 0.6);
	// Value noise bunches around 0.5: stretched back to the full range.
	float noise = clamp(
			0.5 + (fire_noise(flowing(sphere_point) * noise_scale) - 0.5) * 1.9, 0.0, 1.0);
	float tear = torn();
	// The foot goes first and the crown last; the far half is always more open.
	float left = noise + sphere_point.y * 0.3 * tear - tear * 1.3 + 0.1
			- (FRONT_FACING ? 0.0 : 0.12 * smoothstep(0.0, 0.2, tear));
	float pixel = max(fwidth(left), 0.004);
	float body = smoothstep(-pixel, pixel, left);
	float edge = (1.0 - smoothstep(0.0, edge_width, left)) * smoothstep(0.0, 0.12, tear);
	float heat = thick * 0.5 + (noise - 0.5) * 1.35 + 0.1 - tear * 0.25 + heat_boost + edge * 0.75
			- cooling * smoothstep(0.05, 0.3, age);
	float burning = energy * (1.0 + flare * (heat_boost + edge));
	vec3 flame = texture(fire_ramp, vec2(clamp(banded(clamp(heat, 0.0, 1.0)), 0.3, 1.0), 0.5)).rgb;
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = VERTEX.z - scene_point.z / scene_point.w;
	float shown = body
			* smoothstep(0.0, ground_fade, behind)
			* smoothstep(0.0, 0.2, facing)
			* smoothstep(near_fade.x, near_fade.y, -VERTEX.z)
			* (1.0 - smoothstep(0.85, 1.0, age));

	ALBEDO = flame * burning * shown * (FRONT_FACING ? 1.0 : far_side);
	ALPHA = shown * mix(cover, 0.15, tear) * (FRONT_FACING ? 1.0 : 0.5);
}
