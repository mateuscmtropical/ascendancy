class_name TavernSchedule
extends RefCounted
## Horário da taverna à noite, só contas (sem nós): a hora do dia (SkyClock: 0 = nascer do sol,
## 0.5 = pôr do sol) vira "progresso da noite" (0 no pôr do sol, 0.5 no nascer) e cada freguês
## tem a hora de estar sentado e a de começar a sair. No relógio do jogo 0 é 6h, então 19h30
## é 0.5625 e o amanhecer das 6h é 0.0.

enum Phase { AWAY, ARRIVING, INSIDE, LEAVING }

const SUNSET: float = 0.5
## Progresso da noite em que todos já estão sentados: 19h30.
const SEATED_BY: float = 0.0625
## Entre o pôr do sol e as 19h30 cada um chega numa hora (mínimo, máximo) de estar sentado.
const SEATED_WINDOW: Vector2 = Vector2(0.043, SEATED_BY)
## Madrugada (5h15 a 5h55) em que cada um começa a ir embora, antes do sol nascer.
const LEAVE_WINDOW: Vector2 = Vector2(0.469, 0.495)
const NIGHT_LENGTH: float = 0.5


## 0 no pôr do sol, 0.5 no nascer do sol, quase 1 de dia (a taverna só abre dentro da noite).
static func night_progress(time_of_day: float) -> float:
	return fposmod(time_of_day - SUNSET, 1.0)


## Quanto do caminho (0 = ponto de saída na rua, 1 = no assento) o freguês já andou: sobe a
## caminhada de chegada que termina em seated_at e desce a de saída que começa em leaves_at.
## walk_span é a duração de uma caminhada, em fração do dia.
static func along(
	time_of_day: float, seated_at: float, leaves_at: float, walk_span: float
) -> float:
	return along_at_progress(night_progress(time_of_day), seated_at, leaves_at, walk_span)


## O mesmo horário, para quem já consultou a fração da noite neste quadro.
static func along_at_progress(
	progress: float, seated_at: float, leaves_at: float, walk_span: float
) -> float:
	var arriving: float = clampf((progress - (seated_at - walk_span)) / walk_span, 0.0, 1.0)
	var leaving: float = clampf(1.0 - (progress - leaves_at) / walk_span, 0.0, 1.0)

	return minf(arriving, leaving)


static func phase_at(
	time_of_day: float, seated_at: float, leaves_at: float, walk_span: float
) -> Phase:
	var progress: float = night_progress(time_of_day)
	var walked: float = along_at_progress(progress, seated_at, leaves_at, walk_span)

	return phase_of(walked, progress > leaves_at)


static func phase_of(walked: float, is_late: bool) -> Phase:
	if walked <= 0.0:
		return Phase.AWAY

	if walked >= 1.0:
		return Phase.INSIDE

	return Phase.LEAVING if is_late else Phase.ARRIVING


## Há música e conversa de noite na taverna: do pôr do sol até o nascer.
static func is_open(time_of_day: float) -> bool:
	return night_progress(time_of_day) < NIGHT_LENGTH


## Número da noite (a que começa no pôr do sol e vai até o nascer do dia seguinte).
static func night_index(game_seconds: float, cycle_seconds: float, start_time_of_day: float) -> int:
	return SkyClock.day_index(
		game_seconds - SUNSET * cycle_seconds, cycle_seconds, start_time_of_day
	)


## Quantos fregueses a noite chama (entre minimum e maximum), sempre os mesmos para a mesma noite.
static func headcount_for(night: int, minimum: int, maximum: int) -> int:
	return minimum + posmod(night * 3 + 2, maximum - minimum + 1)
