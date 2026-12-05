class_name WaterBuoyancy
extends RefCounted
## Física de boiar do entulho solto (BreakablePiece): empuxo pela parte do pedaço que está debaixo
## d'água e arrasto contra a água, que corre rio abaixo. Só contas (testáveis sem cena); quem aplica
## a aceleração é WaterFloaters.
##
## O corpo do pedaço tem sempre a mesma massa por volume (BreakablePiece.DENSITY), seja madeira ou
## pedra. Por isso o empuxo é medido contra a densidade do MATERIAL: a aceleração para cima é
## g * parte submersa * densidade da água / densidade do material. Madeira (menos densa que a água)
## sobe até a parte submersa igualar o peso e fica na superfície; pedra (mais densa) nunca ganha
## empuxo que vença o peso e afunda, devagar pelo arrasto.

const WATER_DENSITY: float = 1000.0
const GRAVITY: float = 9.8
## Arrasto (1/s) por parte submersa: dois eixos horizontais e o vertical, que segura a descida.
const DRAG: Vector3 = Vector3(1.6, 5.0, 1.6)
## Densidade (kg/m3) de cada material do entulho.
const DENSITY_BY_SUBSTANCE: Dictionary[Destruction.Substance, float] = {
	Destruction.Substance.WOOD: 600.0,
	Destruction.Substance.PLASTER: 1800.0,
	Destruction.Substance.STONE: 2600.0,
	Destruction.Substance.EARTH: 1700.0,
}


## Quanto da altura do pedaço (0 a 1) está abaixo do nível d'água; bottom é o y do fundo dele.
static func submerged_share(bottom: float, height: float, level: float) -> float:
	return clampf((level - bottom) / maxf(height, 0.001), 0.0, 1.0)


## O material boia (é menos denso que a água)?
static func floats(substance: Destruction.Substance) -> bool:
	return DENSITY_BY_SUBSTANCE[substance] < WATER_DENSITY


## Aceleração (m/s2) que a água dá a um pedaço com a parte share submersa, velocidade velocity e
## água correndo a flow (x, z em m/s). A gravidade do motor continua valendo por cima.
static func acceleration(
	substance: Destruction.Substance, share: float, velocity: Vector3, flow: Vector2
) -> Vector3:
	var lift: float = GRAVITY * share * WATER_DENSITY / DENSITY_BY_SUBSTANCE[substance]
	var relative: Vector3 = velocity - Vector3(flow.x, 0.0, flow.y)

	return Vector3.UP * lift - relative * DRAG * share
