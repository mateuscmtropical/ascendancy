// Anéis das batidas na água (WaterWorld.splash_at), em coordenadas do mundo: o rio e as águas
// paradas (WaterPool) usam o mesmo, e WaterWorld manda as batidas para todos os materiais.

const int MAX_HITS = 16;

group_uniforms hits;
uniform vec4 ripple_hits[MAX_HITS];
uniform int ripple_hit_count = 0;
uniform float water_clock = 0.0;
uniform float hit_life_base = 1.4;
uniform float hit_life_per_strength = 1.6;
uniform float hit_ring_speed = 3.2;
group_uniforms;

// xy = inclinação extra da superfície, z = coroa de espuma na frente de cada anel.
vec3 ring_waves(vec2 position) {
	vec2 slope = vec2(0.0);
	float foam = 0.0;

	for (int index = 0; index < min(ripple_hit_count, MAX_HITS); index++) {
		vec4 hit = ripple_hits[index];
		float age = water_clock - hit.z;
		float life = hit_life_base + hit.w * hit_life_per_strength;
		vec2 away = position - hit.xy;
		float distance_to_hit = length(away);
		float wave = distance_to_hit - age * hit_ring_speed * (0.6 + 0.25 * hit.w);
		float fade = clamp(1.0 - age / life, 0.0, 1.0);
		float envelope = exp(-wave * wave * 1.6) * fade * hit.w / (1.0 + distance_to_hit * 0.35);

		if (age < 0.0 || age > life) {
			continue;
		}

		slope += normalize(away + vec2(0.0001)) * sin(wave * 5.5) * envelope * 0.8;
		foam = max(foam, exp(-wave * wave * 26.0) * fade * min(hit.w, 2.0) / (1.0 + distance_to_hit * 0.2));
	}

	return vec3(slope, foam);
}
