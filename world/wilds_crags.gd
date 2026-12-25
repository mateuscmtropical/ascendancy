class_name WildsCrags
extends RefCounted
## Falésias das montanhas: a ladeira vira degraus de altura STEP, com parede de pedra a pique e
## patamar de relva em cima, e a linha da parede anda em ziguezague como pedra lascada. Onde a terra
## é quase plana o mesmo degrau sai suave, então não aparece muro no meio do campo. É altura de
## verdade: colisão, plantas, lugares e relevo distante leem todos a mesma conta (WildsTerrain).

const STEP: float = 16.0
## Parte de cada degrau que é patamar (no resto a ladeira sobe tudo o que falta): da mais estreita
## à mais larga. Muda de degrau para degrau e de um trecho da serra para outro; onde ela some,
## duas paredes viram uma só, alta. Com a mesma em todo lado a serra parecia arrozal.
const LEDGES: Vector2 = Vector2(0.12, 0.84)
## Quanto do degrau entra: o resto é a ladeira de antes, e o patamar ainda pende um pouco.
const STRENGTH: float = 0.88
## Devolve em média o que o patamar tira, para a serra não baixar.
const MEAN_LIFT: float = 0.27
## Parte de montanha (WildsTerrain.mountain_share) em que os degraus começam e em que são inteiros.
const MOUNTAIN_RANGE: Vector2 = Vector2(0.06, 0.4)
## As quinas da parede: tamanho das lascas em metros e quanto elas sobem e descem a linha dela.
const CHIP_FREQUENCY: float = 1.0 / 26.0
const CHIP_HEIGHT: float = 6.0
## Curva larga da linha: os degraus não seguem curva de nível.
const BEND_FREQUENCY: float = 1.0 / 150.0
const BEND_HEIGHT: float = 13.0
## Trechos de patamar largo e de parede inteira.
const REGION_FREQUENCY: float = 1.0 / 95.0

## As passagens: grotas em que a ladeira de antes fica inteira, para se subir a serra a pé. Correm
## onde este ruído cruza o zero; aqui, até onde não há degrau nenhum e onde eles voltam inteiros.
const PASS_FREQUENCY: float = 1.0 / 260.0
const PASS_WIDTH: Vector2 = Vector2(0.09, 0.24)
## Em volta dos lugares do andar a serra fica como era: aqui, os metros além da beira do lugar em
## que não há degrau nenhum e em que eles voltam inteiros. O caminho até a porta não pode sumir.
const PLACE_MARGIN: Vector2 = Vector2(90.0, 190.0)
## O mesmo na beira das estradas, que cruzam a serra com lugar para um encontro de cada lado.
const ROAD_MARGIN: Vector2 = Vector2(6.0, 18.0)
## E em volta do que há na beira delas (WaysidePlan), além do raio de cada um.
const WAYSIDE_MARGIN: Vector2 = Vector2(3.0, 20.0)

var _chips: FastNoiseLite = FastNoiseLite.new()
var _bends: FastNoiseLite = _smooth_noise(BEND_FREQUENCY)
var _regions: FastNoiseLite = _smooth_noise(REGION_FREQUENCY)
var _passes: FastNoiseLite = _smooth_noise(PASS_FREQUENCY)
## Centro (x, z) e meio lado de cada lugar.
var _places: PackedVector3Array = PackedVector3Array()

## Centro (x, z) e raio do que há na beira das estradas, pela casa de 64 m do WaysidePlan.
var _waysides: Dictionary[Vector2i, Array] = {}


func _init(noise_seed: int) -> void:
	_chips.seed = noise_seed
	_chips.noise_type = FastNoiseLite.TYPE_CELLULAR
	_chips.frequency = CHIP_FREQUENCY
	_chips.fractal_type = FastNoiseLite.FRACTAL_NONE
	_chips.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	_bends.seed = noise_seed + 1
	_regions.seed = noise_seed + 2
	_passes.seed = noise_seed + 3


## Deixa a serra como era em volta de places.
func spare(places: Array[WildsPlace]) -> void:
	for place in places:
		_places.append(Vector3(place.center.x, place.center.y, place.clear_half))


## O mesmo em volta dos lugares da beira das estradas do andar 1.
func spare_waysides() -> void:
	for spot in WaysidePlan.spots():
		if RoadBridges.has(spot.kind):
			continue

		var middle: Vector2i = Vector2i((spot.at / WaysidePlan.CELL).floor())

		for across in range(-1, 2):
			for down in range(-1, 2):
				_waysides.get_or_add(middle + Vector2i(across, down), []).append(
					Vector3(spot.at.x, spot.at.y, WaysidePlan.ROOM[spot.kind])
				)


## ground com os degraus. mountain: parte de montanha no ponto.
func shaped(
	x: float, z: float, ground: float, mountain: float, trails: WildsTrails = null
) -> float:
	var share: float = smoothstep(MOUNTAIN_RANGE.x, MOUNTAIN_RANGE.y, mountain) * STRENGTH

	if share <= 0.0:
		return ground

	share *= smoothstep(PASS_WIDTH.x, PASS_WIDTH.y, absf(_passes.get_noise_2d(x, z)))
	share *= away_from_places(x, z) * _away_from_waysides(x, z)

	if share > 0.0 and trails != null:
		share *= smoothstep(ROAD_MARGIN.x, ROAD_MARGIN.y, trails.edge_at(x, z))

	if share <= 0.0:
		return ground

	var shift: float = (
		_chips.get_noise_2d(x, z) * CHIP_HEIGHT + _bends.get_noise_2d(x, z) * BEND_HEIGHT
	)
	var wideness: float = _regions.get_noise_2d(x, z)

	return ground + (stepped(ground + shift, wideness) - ground - shift) * share


## 0 junto da beira de um lugar do andar (o quadrado limpo dele), 1 longe de todos.
func away_from_places(x: float, z: float) -> float:
	var nearest: float = PLACE_MARGIN.y

	for place in _places:
		var away: Vector2 = Vector2(absf(x - place.x), absf(z - place.y))

		nearest = minf(nearest, maxf(away.x, away.y) - place.z)

	return smoothstep(PLACE_MARGIN.x, PLACE_MARGIN.y, nearest)


func _away_from_waysides(x: float, z: float) -> float:
	var here: Vector2 = Vector2(x, z)
	var nearest: float = WAYSIDE_MARGIN.y

	for spot: Vector3 in _waysides.get(Vector2i((here / WaysidePlan.CELL).floor()), []):
		nearest = minf(nearest, here.distance_to(Vector2(spot.x, spot.y)) - spot.z)

	return smoothstep(WAYSIDE_MARGIN.x, WAYSIDE_MARGIN.y, nearest)


## Altura com os degraus, em média perto da de antes: nunca longe dela mais que meio degrau.
## wideness: de -1 (parede inteira) a 1 (patamar largo).
static func stepped(height: float, wideness: float) -> float:
	var level: float = height / STEP
	var number: float = floorf(level)
	var climbed: float = level - number
	# Cada degrau sorteia o dele, sempre o mesmo em volta da serra.
	var draw: float = fposmod(sin(number * 12.9898) * 43758.5453, 1.0)
	var ledge: float = clampf(lerpf(0.3, 0.8, draw) + wideness * 0.5, LEDGES.x, LEDGES.y)
	var wall: float = maxf(climbed - ledge, 0.0) / (1.0 - ledge)

	return (number + wall + MEAN_LIFT) * STEP


static func _smooth_noise(frequency: float) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE

	return noise
