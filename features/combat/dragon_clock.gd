class_name DragonClock
extends RefCounted
## O relógio da magia do dragão: em que segundo (0 = soltar) cada coisa acontece e onde o focinho
## está no caminho (DragonPath). Só conta; quem desenha é DragonEffect e quem quebra é DragonSpell.
## Números do Claude, dono não escolheu.

## O portal abre no meio dos círculos que a conjuração desenhou (DragonSpell.CAST_SECONDS).
const PORTAL_FROM: float = 0.0
## O focinho sai do portal, com o rugido, dá as voltas, sobe até perto do círculo e para lá, de cara
## para quem conjura.
const EXIT_FROM: float = 0.35
const HOLD_AT: float = 6.5
## O rugido do ataque: o bote inteiro, calando um instante antes da batida. Dono, 19/12: "abre a
## boca, dá um rugido bem alto, desce com a boca aberta rugindo e explode no chão".
const ATTACK_ROAR_FROM: float = 7.02
## Recua, como quem toma impulso.
const PULLED_AT: float = 6.95
## A cara bate no chão, de boca escancarada, e quase para: a batida tem de ser vista...
const TOUCH_AT: float = 8.5
## ...antes de o estouro (e o clarão dele) começar.
const IMPACT_AT: float = 8.62
## O corpo inteiro ainda passa por dentro do estouro e entra no chão; aqui o rabo já entrou.
const GONE_AT: float = 10.2
## Quanto falta de caminho na parada, quanto ele recua, quanto a cara afunda batendo e quanto de
## corpo ainda entra depois (o dragão inteiro, DragonBody.body_metres), em metros.
const DIVE_METERS: float = 87.0
const PULL_BACK_METERS: float = 6.0
const CONTACT_METERS: float = 1.4
const FEED_METERS: float = 376.0
## O mergulho começa devagar e acelera; o corpo depois da batida também (expoente do tempo).
const DIVE_RUSH: float = 1.8
const FEED_RUSH: float = 1.5
## A saída começa este tanto mais rápida que a média e termina o mesmo tanto mais devagar.
const EXIT_EASE: float = 0.35
## A boca (x segundo, y abertura: 0 fechada, 1 escancarada): sai do portal rugindo, fecha nas
## voltas e escancara no rugido do ataque, até o chão.
const MOUTH: PackedVector2Array = [
	Vector2(EXIT_FROM, 0.5),
	Vector2(0.9, 1.0),
	Vector2(1.9, 0.9),
	Vector2(2.5, 0.15),
	Vector2(6.8, 0.1),
	Vector2(7.1, 1.0),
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
	var dive: float = share(seconds, PULLED_AT, TOUCH_AT)
	var sunk: float = share(seconds, TOUCH_AT, IMPACT_AT)
	var fed: float = share(seconds, IMPACT_AT, GONE_AT)

	if seconds < HOLD_AT:
		return hold * (out + EXIT_EASE * out * (1.0 - out))

	if seconds < PULLED_AT:
		return lerpf(hold, pulled, smoothstep(0.0, 1.0, share(seconds, HOLD_AT, PULLED_AT)))

	if seconds < TOUCH_AT:
		return lerpf(pulled, path_length, dive ** DIVE_RUSH)

	return path_length + CONTACT_METERS * sunk * (2.0 - sunk) + FEED_METERS * fed ** FEED_RUSH
