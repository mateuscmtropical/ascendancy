class_name WildsLedges
extends RefCounted
## Degraus baixos de pedra no campo aberto: a terra sobe dois a cinco metros numa parede curta e
## volta a descer devagar atrás dela. Cada parede acompanha a encosta, some nas duas pontas (dá
## para contornar a pé) e não chega perto de lugares, estradas, rios nem serras. É altura de
## verdade, somada em WildsTerrain.height_at.

## Metros de subida da terra entre um degrau e o seguinte.
const SPACING: float = 11.0
## Altura da parede, da mais baixa à mais alta: cada degrau sorteia a dele.
const HEIGHT: Vector2 = Vector2(2.2, 5.2)
## Parte do degrau que é parede; no resto a terra desce de volta.
const WALL: float = 0.03
## Curva larga da linha da parede, e as quinas dela.
const BEND_FREQUENCY: float = 1.0 / 210.0
const BEND_HEIGHT: float = 17.0
const CHIP_FREQUENCY: float = 1.0 / 15.0
const CHIP_HEIGHT: float = 1.0
## Os trechos com degraus: onde este ruído passa de x eles começam, de y em diante são inteiros.
const REGION_FREQUENCY: float = 1.0 / 130.0
const REGION_RANGE: Vector2 = Vector2(0.0, 0.3)
## Parte de campo aberto (WildsSwell) e de montanha em que os degraus começam e em que são inteiros.
const OPEN_RANGE: Vector2 = Vector2(0.55, 1.0)
const MOUNTAIN_RANGE: Vector2 = Vector2(0.12, 0.02)
const ROAD_MARGIN: Vector2 = Vector2(6.0, 20.0)

var _bends: FastNoiseLite = FastNoiseLite.new()
var _chips: FastNoiseLite = FastNoiseLite.new()
var _regions: FastNoiseLite = FastNoiseLite.new()


func _init(noise_seed: int) -> void:
	for noise: FastNoiseLite in [_bends, _chips, _regions]:
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE

	_bends.seed = noise_seed
	_bends.frequency = BEND_FREQUENCY
	_chips.seed = noise_seed + 1
	_chips.noise_type = FastNoiseLite.TYPE_CELLULAR
	_chips.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	_chips.frequency = CHIP_FREQUENCY
	_regions.seed = noise_seed + 2
	_regions.frequency = REGION_FREQUENCY


## Metros que o degrau soma ao chão. open_share: campo aberto e seco no ponto.
func lift(
	x: float,
	z: float,
	ground: float,
	open_share: float,
	mountain: float,
	trails: WildsTrails = null
) -> float:
	var share: float = smoothstep(OPEN_RANGE.x, OPEN_RANGE.y, open_share)

	if share <= 0.0 or mountain >= MOUNTAIN_RANGE.x:
		return 0.0

	share *= smoothstep(REGION_RANGE.x, REGION_RANGE.y, _regions.get_noise_2d(x, z))
	share *= smoothstep(MOUNTAIN_RANGE.x, MOUNTAIN_RANGE.y, mountain)

	if share > 0.0 and trails != null:
		share *= smoothstep(ROAD_MARGIN.x, ROAD_MARGIN.y, trails.edge_at(x, z))

	if share <= 0.0:
		return 0.0

	var bend: float = _bends.get_noise_2d(x, z) * BEND_HEIGHT

	return risen(ground + bend + _chips.get_noise_2d(x, z) * CHIP_HEIGHT) * share


## Altura do degrau sobre a terra em height: sobe de uma vez e desce devagar até o seguinte.
static func risen(height: float) -> float:
	var level: float = height / SPACING
	var number: float = floorf(level)
	var climbed: float = level - number
	var draw: float = fposmod(sin(number * 78.233) * 43758.5453, 1.0)
	var wall: float = minf(climbed / WALL, 1.0)

	return lerpf(HEIGHT.x, HEIGHT.y, draw) * wall * (1.0 - climbed) / (1.0 - WALL * wall)
