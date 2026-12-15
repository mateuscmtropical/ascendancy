class_name HitStop
extends RefCounted
## Parada no golpe para o jogo todo (Engine.time_scale): um dono só, para duas paradas seguidas
## (golpe de espada e estrondo de magia) nunca deixarem a escala presa. Cada parada conta enquanto
## dura; a escala de antes é guardada uma vez e volta quando a última termina. Os relógios são
## timers do próprio motor que ignoram a escala (nunca o relógio da parede: gravando em quadro
## fixo ou nos testes sem tela, o tempo do motor e o da parede andam diferente).

## Quase parado, não congelado: a física segue, só devagar.
const STOPPED_TIME_SCALE: float = 0.05

static var _scale_before: float = NAN
static var _open_stops: int = 0
## Muda a cada release(): paradas que começaram antes não mexem nas de depois.
static var _generation: int = 0


static func is_stopped() -> bool:
	return not is_nan(_scale_before)


## Para o mundo por seconds sem escala, depois de delay_seconds (o golpe chega, então o tempo
## para: vende o acerto). time_scale: how slow (the blow that kills the player is a slow motion,
## not a stop).
static func stop(
	tree: SceneTree,
	seconds: float,
	delay_seconds: float = 0.0,
	time_scale: float = STOPPED_TIME_SCALE
) -> void:
	var generation: int

	if delay_seconds > 0.0:
		await tree.create_timer(delay_seconds, true, false, true).timeout

	if not is_stopped():
		_scale_before = Engine.time_scale
		Engine.time_scale = time_scale

	generation = _generation
	_open_stops += 1
	await tree.create_timer(seconds, true, false, true).timeout

	if generation != _generation:
		return

	_open_stops -= 1

	if _open_stops == 0:
		release()


## A escala do jogo fora das paradas (a roda de itens desacelera o mundo): parado agora, vale
## quando a parada acabar.
static func set_base_scale(value: float) -> void:
	if is_stopped():
		_scale_before = value
	else:
		Engine.time_scale = value


## Volta a escala de antes na hora (cena saindo, pausa).
static func release() -> void:
	_generation += 1
	_open_stops = 0

	if not is_stopped():
		return

	Engine.time_scale = _scale_before
	_scale_before = NAN
