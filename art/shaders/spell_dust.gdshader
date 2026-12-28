shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The grains of a starter spell (SpellDust), hundreds in one draw and all moved here: thrown out by
// a hit and falling, or drawn in from the body to the hand while the spell is held. Their shape and
// their way are the spell's: glints that hang and twinkle (stars), threads and torn leaves that wheel
// round the hit (wind), splinters that fly, spin and drop (ice).

const int STARS = 0;
const int WIND = 1;
const int ICE = 2;

instance uniform vec4 tint : source_color = vec4(0.7, 0.6, 1.0, 1.0);
instance uniform float age = 0.0;
instance uniform float reach = 1.0;
instance uniform bool gathering = false;
instance uniform int kind = 0;
// Thrown: which way the hit went (m), the grains lean along it. Drawn in: from where, from the hand.
instance uniform vec3 way = vec3(0.0);
// Of the way the dart came: some grains are left along it.
instance uniform vec3 trail = vec3(0.0);
uniform float energy = 2.1;
uniform float cover = 0.85;

varying float bright;
varying flat vec2 seeds;
varying flat float is_core;


void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float angle = seed.x * TAU;
	float life = (kind == ICE ? 0.45 : 0.6) + seed.y * (kind == STARS ? 1.0 : 0.6);
	float t = clamp(age / life, 0.0, 1.0);
	float grain = 0.035 + seed.y * seed.y * 0.1;
	float stretch = 1.0;
	vec3 out_way = normalize(vec3(cos(angle), seed.w * 1.7 - 0.5, sin(angle)));
	vec3 point;
	vec3 along = out_way;

	is_core = 0.0;
	seeds = seed.zy;

	if (gathering) {
		// A spiral from round the body to the hand, faster as it closes.
		t = fract(age * (0.5 + 0.6 * seed.y) + seed.w);
		float turn = angle + t * 5.0;
		float wide = reach * (0.35 + seed.z) * (1.0 - t * t);

		point = way * (1.0 - t) * (1.0 - t) + vec3(cos(turn), sin(angle * 3.0) * 0.8, sin(turn)) * wide;
		along = normalize(vec3(-sin(turn), 0.4, cos(turn)) - point * t);
		stretch = 1.0 + 3.0 * t;
		bright = sin(t * PI) * (0.6 + t);
	} else {
		float gone = 1.0 - pow(1.0 - t, 3.5);
		float far = reach * (0.35 + seed.z * 1.25);

		point = (out_way + way * (0.4 + seed.z)) * far * gone;

		if (kind == WIND) {
			// Swept round as it goes, and up.
			float turn = gone * 2.2;

			point.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * point.xz;
			point.y += t * 0.7 * reach * seed.w;
			along = normalize(vec3(-point.z, 0.25, point.x) + 0.0001);
			stretch = 2.0 + 6.0 * (1.0 - gone);
		} else {
			point.y -= (kind == ICE ? 5.5 : 0.9) * t * t * life * life;
			stretch = 1.0 + 7.0 * (1.0 - gone) * (kind == ICE ? 0.6 : 1.0);
		}

		if (dot(trail, trail) > 0.01 && seed.x < 0.4) {
			point = trail * seed.w + out_way * reach * 0.22 * gone;
			point.y -= 0.5 * t * t;
			stretch = 1.0;
		}

		// Twinkles as it dies.
		bright = (1.0 - t * t) * (0.75 + 0.45 * sin(age * (20.0 + 25.0 * seed.y) + angle * 5.0));
	}

	if (INSTANCE_ID == 0) {
		is_core = 1.0;
		point = vec3(0.0);
		grain = reach * (gathering ? 0.42 : 1.5);
		stretch = 1.0;
		bright = gathering ? 0.45 + 0.12 * sin(age * 19.0) : exp(-age * 12.0);
	}

	vec2 flat_way = normalize((VIEW_MATRIX * vec4(along, 0.0)).xy + vec2(0.0001));
	vec2 spun = kind == ICE && !gathering
			? vec2(cos(age * 14.0 + angle), sin(age * 14.0 + angle)) : flat_way;
	vec2 facing = mix(flat_way, normalize(spun + vec2(0.0001)), clamp(t * 3.0, 0.0, 1.0));
	vec2 corner = facing * VERTEX.x * stretch + vec2(-facing.y, facing.x) * VERTEX.y;

	VERTEX = point + mat3(INV_VIEW_MATRIX) * vec3(corner * grain, 0.0);
}


void fragment() {
	vec2 point = abs(UV * 2.0 - 1.0);
	float away = length(point);
	float soft = pow(max(1.0 - away, 0.0), 2.0);
	float hot;

	if (is_core > 0.5) {
		hot = pow(max(1.0 - away, 0.0), 4.0) * 0.7;
		soft *= 0.55;
	} else if (kind == STARS) {
		hot = max(1.0 - point.x - point.y * 7.0, 0.0) + max(1.0 - point.y - point.x * 7.0, 0.0);
		hot += smoothstep(0.3, 0.12, away);
	} else if (kind == ICE) {
		// A splinter: pointed at both ends, one face lighter.
		hot = smoothstep(0.06, 0.0, point.y * 2.2 + point.x - 0.9) * (UV.y > 0.5 ? 1.0 : 0.55);
	} else {
		hot = smoothstep(0.5, 0.0, point.y + point.x * point.x * 0.5) * (0.35 + 0.4 * seeds.x);
	}

	float light = clamp(hot + soft * 0.4, 0.0, 1.0) * clamp(bright, 0.0, 1.4);

	// Held in the hand they are of the colour of the spell; only a hit burns white.
	float white = clamp(hot * (gathering ? 0.35 : 0.7), 0.0, 1.0);

	ALBEDO = mix(pow(tint.rgb, vec3(2.4)), vec3(1.0), white) * energy * light;
	ALPHA = clamp(light * cover, 0.0, 1.0);
}
