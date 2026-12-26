class_name BarrowTimetable
extends RefCounted
## O horário da Old Barrow: a que distância do laço ela está em cada instante. Função pura do
## tempo de jogo, como a carroça e o céu: quem tem o mesmo relógio a vê no mesmo lugar, e ela anda
## certa mesmo longe de todo mundo. Uma volta leva LAP_DAYS dias; ela chega à parada de casa às
## HOME_TIME do dia e para menos tempo nas outras. O passo sai do que sobra: 5 a 6 m/s, mais do que
## o herói corre e menos do que ele dispara. Números do Claude, dono não escolheu.

const LAP_DAYS: float = 2.0
## Hora da chegada em casa (0 nascer do sol, 0,25 meio-dia): pouco depois de o jogo começar.
const HOME_TIME: float = 0.2
const HOME_REST_SECONDS: float = 187.0
const HALT_REST_SECONDS: float = 100.0
## Tempo de ganhar e de perder o passo.
const EASE_SECONDS: float = 12.0
## Tempo de deitar depois de parar e de levantar antes de sair.
const SIT_SECONDS: float = 8.0


## Um instante dela.
class Moment:
	## Metros andados desde a parada de casa, nesta volta.
	var travelled: float = 0.0
	## Metros por segundo agora.
	var speed: float = 0.0
	## Quanto ela está deitada (0 de pé, 1 com a barriga no chão).
	var sit: float = 0.0
	## A parada em que está (posição em halts), ou -1 andando.
	var halt: int = -1
	## Segundos até sair (parada) ou até chegar (andando).
	var seconds_left: float = 0.0
	## A próxima parada, ou esta mesma, se está parada.
	var next_halt: int = 0


## As paradas pela ordem da volta, a de casa primeiro: {name, travelled}.
var halts: Array[Dictionary] = []
var lap_length: float = 0.0
var lap_seconds: float = 0.0
## Velocidade do passo cheio.
var walk_speed: float = 0.0
var day_seconds: float = 0.0
## Quando chega e quando sai de cada parada, em segundos da volta.
var _arrivals: PackedFloat32Array = PackedFloat32Array()
var _departures: PackedFloat32Array = PackedFloat32Array()


func _init(length: float, stops: Array[Dictionary], seconds_of_day: float) -> void:
	var resting: float = HOME_REST_SECONDS + HALT_REST_SECONDS * (stops.size() - 1)

	lap_length = length
	halts = stops
	day_seconds = seconds_of_day
	lap_seconds = LAP_DAYS * seconds_of_day
	walk_speed = length / (lap_seconds - resting - EASE_SECONDS * stops.size())

	for index in stops.size():
		var arrival: float = 0.0

		if index > 0:
			arrival = _departures[index - 1] + _leg_seconds(index - 1)

		_arrivals.append(arrival)
		_departures.append(arrival + (HOME_REST_SECONDS if index == 0 else HALT_REST_SECONDS))


## clock_seconds conta do nascer do sol do primeiro dia.
func moment_at(clock_seconds: float) -> Moment:
	var now: float = fposmod(clock_seconds - HOME_TIME * day_seconds, lap_seconds)
	var last: int = _arrivals.bsearch(now, false) - 1

	return _resting(last, now) if now < _departures[last] else _walking(last, now)


## Quanto falta para ela chegar à parada (0 a uma volta inteira).
func seconds_until(halt: int, clock_seconds: float) -> float:
	return fposmod(_arrivals[halt] - (clock_seconds - HOME_TIME * day_seconds), lap_seconds)


func _resting(halt: int, now: float) -> Moment:
	var moment: Moment = Moment.new()

	moment.travelled = halts[halt]["travelled"]
	moment.halt = halt
	moment.next_halt = halt
	moment.seconds_left = _departures[halt] - now
	moment.sit = (
		smoothstep(0.0, SIT_SECONDS, now - _arrivals[halt])
		* smoothstep(0.0, SIT_SECONDS, moment.seconds_left)
	)

	return moment


func _walking(from_halt: int, now: float) -> Moment:
	var moment: Moment = Moment.new()
	var since: float = now - _departures[from_halt]
	var left: float = _leg_seconds(from_halt) - since
	var gained: float = walk_speed / EASE_SECONDS

	moment.next_halt = (from_halt + 1) % halts.size()
	moment.seconds_left = left
	moment.speed = minf(minf(since, left), EASE_SECONDS) * gained
	moment.travelled = halts[from_halt]["travelled"]

	if since < EASE_SECONDS:
		moment.travelled += 0.5 * gained * since * since
	elif left < EASE_SECONDS:
		moment.travelled += _leg_length(from_halt) - 0.5 * gained * left * left
	else:
		moment.travelled += walk_speed * (since - EASE_SECONDS * 0.5)

	return moment


func _leg_length(from_halt: int) -> float:
	var is_last: bool = from_halt == halts.size() - 1
	var end: float = lap_length if is_last else float(halts[from_halt + 1]["travelled"])

	return end - float(halts[from_halt]["travelled"])


func _leg_seconds(from_halt: int) -> float:
	return _leg_length(from_halt) / walk_speed + EASE_SECONDS
