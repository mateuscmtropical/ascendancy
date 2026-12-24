class_name WildsCrags
extends RefCounted
## Falésias das montanhas: a ladeira vira degraus de altura STEP, com parede de pedra a pique e
## patamar de relva em cima, e a linha da parede anda em ziguezague como pedra lascada. Onde a terra
## é quase plana o mesmo degrau sai suave, então não aparece muro no meio do campo. É altura de
## verdade: colisão, plantas, lugares e relevo distante leem todos a mesma conta (WildsTerrain).

const STEP: float = 13.0
## Parte de cada degrau que é patamar; no resto a ladeira sobe tudo o que falta.
const LEDGE: float = 0.68
## Quanto do degrau entra: o resto é a ladeira de antes, e o patamar ainda pende um pouco.
const STRENGTH: float = 0.86
## Parte de montanha (WildsTerrain.mountain_share) em que os degraus começam e em que são inteiros.
const MOUNTAIN_RANGE: Vector2 = Vector2(0.06, 0.4)
## As quinas da parede: tamanho das lascas em metros e quanto elas sobem e descem a linha dela.
const CHIP_FREQUENCY: float = 1.0 / 24.0
const CHIP_HEIGHT: float = 4.5
## Curva larga da linha: os degraus não seguem curva de nível.
const BEND_FREQUENCY: float = 1.0 / 130.0
const BEND_HEIGHT: float = 9.0

var _chips: FastNoiseLite = FastNoiseLite.new()
var _bends: FastNoiseLite = FastNoiseLite.new()


func _init(noise_seed: int) -> void:
	_chips.seed = noise_seed
	_chips.noise_type = FastNoiseLite.TYPE_CELLULAR
	_chips.frequency = CHIP_FREQUENCY
	_chips.fractal_type = FastNoiseLite.FRACTAL_NONE
	_chips.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	_bends.seed = noise_seed + 1
	_bends.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_bends.frequency = BEND_FREQUENCY
	_bends.fractal_type = FastNoiseLite.FRACTAL_NONE


## ground com os degraus. mountain: parte de montanha no ponto.
func shaped(x: float, z: float, ground: float, mountain: float) -> float:
	var share: float = smoothstep(MOUNTAIN_RANGE.x, MOUNTAIN_RANGE.y, mountain) * STRENGTH

	if share <= 0.0:
		return ground

	var shift: float = (
		_chips.get_noise_2d(x, z) * CHIP_HEIGHT + _bends.get_noise_2d(x, z) * BEND_HEIGHT
	)

	return ground + (stepped(ground + shift) - ground - shift) * share


## Altura com os degraus, na média igual à de antes: nunca longe dela mais que meio patamar.
static func stepped(height: float) -> float:
	var level: float = height / STEP
	var climbed: float = level - floorf(level)
	var wall: float = maxf(climbed - LEDGE, 0.0) / (1.0 - LEDGE)

	return (floorf(level) + wall + LEDGE * 0.5) * STEP
