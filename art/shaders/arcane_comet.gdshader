shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// The body of the mage's orb in flight (ArmorSpells): a drop of arcane fire with its head round the
// orb and a tail that runs back, thins, whips and is torn into tongues. Drawn on a plain
// CylinderMesh of radius and height 1 (its top the head): the drop is cut out of it here, so it can
// grow long without a new mesh. Broken into bands, as the hero's ball of fire (fireball_orb).

uniform sampler2D fire_ramp : source_color, repeat_disable;
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform float energy = 2.1;
uniform float bands = 5.0;
// How fast the fire runs back along the tail (lengths a second) and how much it turns round it.
uniform float flow = 2.3;
uniform float twist = 0.6;
// How far the tip of the tail whips, in radii.
uniform float whip = 0.55;
// Where along the drop it is widest.
uniform float head = 0.16;

instance uniform float seed = 0.0;

varying float along;


// The half width of the drop at this share of its length: a round head, then a long taper.
float width_at(float share) {
	float front = clamp(share / head, 0.0, 1.0);
	float back = clamp((share - head) / (1.0 - head), 0.0, 1.0);

	return sqrt(max(1.0 - (1.0 - front) * (1.0 - front), 0.0)) * pow(1.0 - back, 0.8);
}


float banded(float value) {
	float scaled = value * bands;

	return clamp((floor(scaled) + smoothstep(0.35, 0.65, fract(scaled))) / bands, 0.0, 1.0);
}


void vertex() {
	float loose = 0.0;

	// The side of a CylinderMesh takes the upper half of the picture.
	along = clamp(UV.y * 2.0, 0.0, 1.0);
	loose = along * along * whip;
	NORMAL = normalize(vec3(NORMAL.x, (width_at(along + 0.02) - width_at(along - 0.02)) * 25.0, NORMAL.z));
	VERTEX.xz *= width_at(along) * (1.0 + 0.12 * sin(along * 16.0 - TIME * 31.0 + seed * TAU));
	VERTEX.x += sin(TIME * 21.0 - along * 7.0 + seed * TAU) * loose;
	VERTEX.z += cos(TIME * 17.0 - along * 6.0 + seed * 9.0) * loose;
}


void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 run = vec2(UV.x * 2.0 + along * twist + seed, along * 0.9 - TIME * flow);
	float tongues = texture(noise_texture, run).r * 0.65
			+ texture(noise_texture, run * vec2(2.0, 1.7) + 0.37).r * 0.35;
	float heat = facing * (1.05 - along * 0.85) + (tongues - 0.5) * 1.1;
	// Eaten from the limb and from the tail, where the noise is low.
	float cover = facing * 0.7 + (tongues - 0.5) * 1.6 + 0.42 - along * 0.95;
	float pixel = max(fwidth(cover), 0.004);

	ALBEDO = texture(fire_ramp, vec2(clamp(banded(heat), 0.14, 1.0), 0.5)).rgb * energy;
	ALPHA = smoothstep(-pixel, pixel, cover) * smoothstep(0.0, 0.2, facing);
}
