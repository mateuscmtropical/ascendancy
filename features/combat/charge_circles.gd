class_name ChargeCircles
extends RefCounted
## O tempo da carga da magia de explosão: um círculo depois do outro, o primeiro devagar (dá para
## ver o desenho nascer) e os outros em camadas por cima. Cada círculo fechado deixa a explosão
## mais forte; o que está no meio do desenho ainda não conta. Quem desenha (MagicCircleStack), quem
## dá a energia (ExplosionSpell) e quem compõe o som (tools_src/compose_sounds.py) seguem este
## relógio.

const COUNT: int = 12
const FIRST_SECONDS: float = 3.0
const FULL_SECONDS: float = 22.0
## Segundos de cada círculo depois do primeiro.
const NEXT_SECONDS: float = (FULL_SECONDS - FIRST_SECONDS) / (COUNT - 1)
## Fração final do desenho de um círculo em que o alvo já anda para o lugar da força dele.
const REACH_SHARE: float = 0.35


## Quantos círculos já fecharam depois de seconds segurando.
static func closed_after(seconds: float) -> int:
	if seconds < FIRST_SECONDS:
		return 0

	return mini(1 + int((seconds - FIRST_SECONDS) / NEXT_SECONDS + 0.001), COUNT)


## Em que segundo o círculo index (0 é o primeiro) fecha.
static func closes_at(index: int) -> float:
	return FIRST_SECONDS + NEXT_SECONDS * index


## Quanto do círculo index (0 a 1) já está desenhado depois de seconds.
static func drawn_share(seconds: float, index: int) -> float:
	var starts: float = closes_at(index - 1) if index > 0 else 0.0

	return clampf(inverse_lerp(starts, closes_at(index), seconds), 0.0, 1.0)


## Força (0 a 1) com closed círculos fechados: o primeiro dá a explosão mais fraca; o último, a
## cheia.
static func strength_of(closed: int) -> float:
	return clampf(float(closed - 1) / (COUNT - 1), 0.0, 1.0)


## A força que o lugar do alvo já espera depois de seconds: parada quase o círculo inteiro (a
## explosão é calculada enquanto isso) e, no fim dele, anda até a força que ele vai dar ao fechar.
static func reach_after(seconds: float) -> float:
	var closed: int = closed_after(seconds)
	var step: float = smoothstep(1.0 - REACH_SHARE, 1.0, drawn_share(seconds, closed))

	return lerpf(strength_of(closed), strength_of(closed + 1), step)
