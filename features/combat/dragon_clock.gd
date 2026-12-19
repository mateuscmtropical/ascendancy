class_name DragonClock
extends RefCounted
## O relógio da magia do dragão: em que segundo (0 = soltar) cada coisa acontece e onde o focinho
## está no caminho (DragonPath). Só conta; quem desenha é DragonEffect e quem quebra é DragonSpell.
## Números do Claude, dono não escolheu.

## O círculo no céu se desenha.
const CIRCLE_FROM: float = 0.15
const CIRCLE_TO: float = 0.95
## O portal abre no meio dele, com o rugido.
const PORTAL_FROM: float = 0.8
## O focinho sai do portal e serpenteia até parar no alto, de boca para o alvo.
const EXIT_FROM: float = 1.0
const HOLD_AT: float = 2.35
## Recua um pouco, como quem toma impulso.
const PULLED_AT: float = 2.6
## A cara bate no chão.
const IMPACT_AT: float = 2.9
## O corpo segue entrando e se desfaz da cabeça para o rabo; aqui não sobra nada dele.
const GONE_AT: float = 3.5
## Quanto falta de caminho na parada, quanto ele recua e quanto o corpo ainda entra depois de
## bater, em metros.
const DIVE_METERS: float = 19.5
const PULL_BACK_METERS: float = 4.0
const FEED_METERS: float = 9.0
## A saída começa este tanto mais rápida que a média e termina o mesmo tanto mais devagar.
const EXIT_EASE: float = 0.35
## A boca (x segundo, y abertura: 0 fechada, 1 escancarada): sai do portal entreaberta, ruge uma vez
## serpenteando, fecha um pouco tomando impulso e escancara no mergulho, até o chão.
const MOUTH: PackedVector2Array = [
	Vector2(EXIT_FROM, 0.45),
	Vector2(1.3, 0.1),
	Vector2(1.55, 1.0),
	Vector2(1.85, 0.9),
	Vector2(2.15, 0.15),
	Vector2(PULLED_AT, 0.4),
	Vector2(2.78, 1.0),
]


## Quanto já passou (0 a 1) do trecho entre from e to.
static func share(seconds: float, from: float, to: float) -> float:
	return clampf((seconds - from) / (to - from), 0.0, 1.0)


## Quanto a boca está aberta (0 a 1).
static func mouth_open(seconds: float) -> float:
	var open: float = MOUTH[0].y

	for index in MOUTH.size() - 1:
		var next: Vector2 = MOUTH[index + 1]

		open = lerpf(open, next.y, smoothstep(0.0, 1.0, share(seconds, MOUTH[index].x, next.x)))

	return open


## Onde o focinho está, em metros de caminho desde o portal; path_length é o chão. Antes de sair,
## 0; depois de bater passa do chão.
static func head_distance(seconds: float, path_length: float) -> float:
	var hold: float = path_length - DIVE_METERS
	var pulled: float = hold - PULL_BACK_METERS
	var out: float = share(seconds, EXIT_FROM, HOLD_AT)
	var dive: float = share(seconds, PULLED_AT, IMPACT_AT)
	var fed: float = share(seconds, IMPACT_AT, GONE_AT)

	if seconds < HOLD_AT:
		return hold * (out + EXIT_EASE * out * (1.0 - out))

	if seconds < PULLED_AT:
		return lerpf(hold, pulled, smoothstep(0.0, 1.0, share(seconds, HOLD_AT, PULLED_AT)))

	if seconds < IMPACT_AT:
		return lerpf(pulled, path_length, dive * dive)

	return path_length + FEED_METERS * fed * (2.0 - fed)
