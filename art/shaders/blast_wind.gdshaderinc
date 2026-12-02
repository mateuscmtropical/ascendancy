// Vento da explosão (BlastWind): a frente abre do centro junto com o anel da onda de choque
// (MushroomCloud) e, onde passa, empurra as plantas para fora; o ar volta, puxa um pouco para dentro
// e elas balançam até parar.

// xyz = centro no chão, w = alcance da onda (m; 0 = sem vento).
global uniform vec4 blast_wind;
// x = segundos desde o estouro, y = segundos até a onda chegar ao alcance, z = força (0 a 1).
global uniform vec4 blast_wind_timing;
// A onda nasce já com esta fração do alcance (a beira da bola de fogo).
const float BLAST_FRONT_START = 0.08;
const float BLAST_RISE_SECONDS = 0.1;
const float BLAST_CALM = 0.65;
const float BLAST_SWING = 2.4;


// Para onde (x e z do mundo) e quanto o vento deita o que está em world_xz: 1 = deitado para fora.
vec2 blast_push(vec2 world_xz) {
	vec2 away = world_xz - blast_wind.xz;
	float reach = blast_wind.w;
	float from_center = length(away);

	if (reach <= 0.0 || from_center >= reach) {
		return vec2(0.0);
	}

	float start = reach * BLAST_FRONT_START;
	float share = clamp((from_center - start) / (reach - start), 0.0, 1.0);
	// O anel desacelera (Tween QUAD, EASE_OUT): este é o instante em que ele passa aqui.
	float arrival = blast_wind_timing.y * (1.0 - sqrt(1.0 - share));
	float since = max(blast_wind_timing.x - arrival, 0.0);
	float swing = smoothstep(0.0, BLAST_RISE_SECONDS, since) * exp(-since * BLAST_CALM) * cos(since * BLAST_SWING);

	return away / max(from_center, 0.01) * swing * (1.0 - share) * blast_wind_timing.z;
}
