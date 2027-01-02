class_name BlastForecast
extends RefCounted
## O que a magia de explosão avisa ao mundo enquanto carrega (Destruction.foresee), para as contas
## do estouro já virem prontas: o estouro se soltasse agora e, depois, o do próximo círculo, que
## fecha logo (quem joga solta no sino dele, quando a conta do anterior já não serve).

## Com a mira e a força paradas por este tempo, avisa.
const REST_SECONDS: float = 0.2
## Quanto a mira treme sem mudar o estouro, em fração da distância do alvo.
const SLACK_SHARE: float = 0.015

var _now: Impact
var _next: Impact
var _rested: float = 0.0


## O que avisar neste passo, com o estouro de agora, o do próximo círculo e a distance do alvo.
func watch(now: Impact, next: Impact, distance: float, delta: float) -> Array[Impact]:
	var settled: Impact = settle(now, distance)
	var rested_before: float = _rested

	if settled != _now or not next.is_like(_next, distance * SLACK_SHARE):
		_now = settled
		_next = next
		_rested = 0.0

		return []

	_rested += delta

	if rested_before >= REST_SECONDS or _rested < REST_SECONDS:
		return []

	return [_now, _next]


## O estouro já previsto que é igual a impact a menos do tremido da mira, ou ele mesmo.
func settle(impact: Impact, distance: float) -> Impact:
	var slack: float = distance * SLACK_SHARE
	if _now != null and impact.is_like(_now, slack):
		return _now
	if _next != null and impact.is_like(_next, slack):
		return _next

	return impact
