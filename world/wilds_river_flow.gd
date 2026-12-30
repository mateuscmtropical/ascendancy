class_name WildsRiverFlow
extends RefCounted
## Correnteza dos rios do mundo gerado: a mesma conta dá a velocidade que a física empurra o que
## boia (WildsRivers.flow_at) e a cor de vértice que o shader da água usa para desenhar a água
## correndo e a espuma da corredeira. A água corre da nascente para o lago, mais rápido onde o
## nível cai mais por metro e onde o canal aperta.

## Velocidade mínima de um rio qualquer (m/s).
const BASE_SPEED: float = 0.6
## Metros por segundo a mais por metro de queda por metro de rio.
const DROP_GAIN: float = 28.0
## Quanto o canal estreito acelera: raiz da razão entre a largura da foz e a do trecho.
const NARROW_GAIN: float = 0.45
## Teto: o que o shader sabe desenhar (a cor do vértice guarda a velocidade nesta escala).
const MAX_SPEED: float = 5.0
## Declive, em metros de queda por metro de rio, a partir do qual a água vira corredeira.
const RAPIDS_SLOPE: float = 0.05
## O alfa do vértice (vertex_color) da água abrigada: sem as cristas brancas do lago aberto.
const SHELTERED: float = 0.75
const OPEN_WATER: float = 1.0
const POND_NARROW: float = 0.62


## Velocidade (m/s) de um trecho que cai drop metros em length metros de rio, de meia largura
## half_width.
static func speed_of(drop: float, length: float, half_width: float) -> float:
	var slope: float = maxf(drop, 0.0) / maxf(length, 0.001)
	var narrow: float = sqrt(WildsRivers.MOUTH_HALF_WIDTH / maxf(half_width, 0.1))
	var speed: float = BASE_SPEED + slope * DROP_GAIN + (narrow - 1.0) * NARROW_GAIN

	return clampf(speed, 0.0, MAX_SPEED)


## Sentido da água num nó de rio a partir do lado da margem dele (a perpendicular do rumo, como
## WildsRivers a guarda): o rumo é a perpendicular de volta.
static func direction_of_side(side: Vector2) -> Vector2:
	return Vector2(-side.y, side.x)


## Cor de vértice da água: rg = sentido (0 a 1 em torno de 0,5), b = velocidade / MAX_SPEED, a = de
## que água é: 1 o lago grande, aberto ao vento, SHELTERED a de rio e lagoa (0 marca o disco que
## enche uma cratera: não é cortado por ela).
static func vertex_color(direction: Vector2, speed: float, water: float = SHELTERED) -> Color:
	var scaled: Vector2 = direction * 0.5 + Vector2.ONE * 0.5

	return Color(scaled.x, scaled.y, clampf(speed / MAX_SPEED, 0.0, 1.0), water)


## De POND_NARROW a 1: quanto do raio a margem da lagoa alcança naquele rumo (from_center). Cada
## lagoa tem as enseadas dela; com o raio puro todas saíam redondas de compasso.
static func pond_reach(from_center: Vector2, center: Vector2) -> float:
	var angle: float = from_center.angle()
	var turn: float = center.x * 0.37 + center.y * 0.73
	var bays: float = (
		0.5 * sin(angle * 2.0 + turn)
		+ 0.3 * sin(angle * 3.0 + turn * 1.7)
		+ 0.2 * sin(angle * 5.0 + turn * 2.3)
	)

	return lerpf(POND_NARROW, 1.0, bays * 0.5 + 0.5)
