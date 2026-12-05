class_name HitStop
extends RefCounted
## Parada no golpe para o jogo todo (Engine.time_scale): um dono só, para duas paradas seguidas
## (golpe de espada e estrondo de magia) nunca deixarem a escala presa. Quem chega durante uma
## parada só a estica; a escala de antes é guardada uma vez e volta no fim da mais longa.
## O relógio corre em segundos reais (o timer ignora a própria escala).

## Quase parado, não congelado: a física segue, só devagar.
const STOPPED_TIME_SCALE: float = 0.05

static var _scale_before: float = NAN
static var _resume_at_usec: int = 0


static func is_stopped() -> bool:
	return not is_nan(_scale_before)


## Para o mundo por seconds reais, depois de delay_seconds reais (o golpe chega, então o tempo
## para: vende o acerto).
static func stop(tree: SceneTree, seconds: float, delay_seconds: float = 0.0) -> void:
	if delay_seconds > 0.0:
		await tree.create_timer(delay_seconds, true, false, true).timeout

	_resume_at_usec = maxi(_resume_at_usec, Time.get_ticks_usec() + int(seconds * 1000000.0))

	if is_stopped():
		return

	_scale_before = Engine.time_scale
	Engine.time_scale = STOPPED_TIME_SCALE

	while Time.get_ticks_usec() < _resume_at_usec:
		var left: float = (_resume_at_usec - Time.get_ticks_usec()) / 1000000.0

		await tree.create_timer(left, true, false, true).timeout

	release()


## Volta a escala de antes na hora (cena saindo, pausa).
static func release() -> void:
	if not is_stopped():
		return

	Engine.time_scale = _scale_before
	_scale_before = NAN
	_resume_at_usec = 0
