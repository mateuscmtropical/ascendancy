class_name CraterProfile
extends RefCounted
## Forma da cratera que o BlastGround cava, medida em frações do raio (along = 1 na beira da
## bacia): quanto afunda, quanto queima e os torrões que tiram a cara de tigela lisa.

const RIM_HEIGHT_SHARE: float = 0.22
const ROUGHNESS_SHARE: float = 0.07
## Subida do paredão (metros por metro) que a explosão deixa numa montanha.
const CLIFF_SLOPE: float = 3.0


## Fração da fundura em along: bacia até o raio, borda levantada em volta, torrões no fundo e na
## borda (roughness, -1 a 1) sumindo depois dela.
static func height_share(along: float, roughness: float) -> float:
	var bowl: float = -pow(maxf(1.0 - along * along, 0.0), 2.0)
	var rim_along: float = clampf((along - 0.7) / (BlastGround.RIM_REACH - 0.7), 0.0, 1.0)
	var rim: float = RIM_HEIGHT_SHARE * pow(sin(PI * rim_along), 2.0)
	var clods: float = roughness * (1.0 - smoothstep(1.0, BlastGround.RIM_REACH, along))

	return bowl + rim + clods * ROUGHNESS_SHARE


## Na encosta a explosão arranca o que fica acima de uma concha: quanto o chão pode subir em along,
## em raios acima do centro. Fora da concha sobra um paredão.
static func cliff_share(along: float) -> float:
	var shell: float = 1.0 - sqrt(maxf(1.0 - along * along, 0.0))

	return shell + maxf(along - 1.0, 0.0) * CLIFF_SLOPE


## Queimado que a cratera deixa: chamuscado no meio, terra revolvida até passar a borda.
static func burn(along: float) -> float:
	var charred: float = lerpf(0.9, BlastGround.SOIL_BURN + 0.05, smoothstep(0.15, 0.9, along))

	return charred * (1.0 - smoothstep(1.25, BlastGround.RIM_REACH, along))


## -1 a 1, fixo por amostra (samples_per_meter amostras por metro). Na grade larga das crateras
## enormes o torrão cresce com ela: menor que a amostra ele viraria espinho.
static func roughness(sample: Vector2i, samples_per_meter: float) -> float:
	var coarse: Vector2 = Vector2(sample) / maxf(samples_per_meter * 0.9, 1.8)

	return sin(coarse.x * 2.3 + sin(coarse.y * 1.7) * 2.0) * cos(coarse.y * 2.9 + coarse.x * 0.6)
