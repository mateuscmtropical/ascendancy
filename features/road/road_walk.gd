class_name RoadWalk
extends RefCounted
## O vaivém de um grupo de viajantes por uma estrada: onde ele está é só conta do relógio do mundo,
## igual para todo jogador e sem guardar nada. Andam de dia, de ponta a ponta e de volta; ao
## escurecer param onde estão, e de manhã seguem dali. Números do Claude, dono não escolheu.

const SPACING: float = 800.0
const LEAST_ROAD: float = 500.0
## Distância que fica entre a ponta do vaivém e a da estrada (o portão, o cruzamento).
const MARGIN: float = 25.0
const SPEEDS: Array[float] = [1.25, 1.35, 1.15]
## Partes do dia (0 é o nascer do sol) em que partem e em que param.
const SET_OFF: float = 0.03

var line: RoadLine
var number: int
var speed: float

var _start: float


func _init(road: RoadLine, group: int, start: float) -> void:
	line = road
	number = group
	speed = SPEEDS[group % SPEEDS.size()]
	_start = start


## Os grupos de todas as estradas, um a cada SPACING metros, com saídas desencontradas.
static func all_on(lines: Array[RoadLine]) -> Array[RoadWalk]:
	var walks: Array[RoadWalk] = []

	for line in lines:
		var count: int = maxi(roundi(line.length / SPACING), 1) if line.length > LEAST_ROAD else 0

		for index in count:
			var share: float = (index + fposmod(walks.size() * 0.37, 0.6)) / count

			walks.append(RoadWalk.new(line, walks.size(), share * 2.0 * _reach_of(line)))

	return walks


func travelled_at(clock: float, day_seconds: float) -> float:
	return MARGIN + pingpong(_gone(clock, day_seconds), _reach_of(line))


## 1 no rumo da linha, -1 de volta.
func way_at(clock: float, day_seconds: float) -> float:
	var reach: float = _reach_of(line)

	return 1.0 if fposmod(_gone(clock, day_seconds), reach * 2.0) < reach else -1.0


static func is_walking(clock: float, day_seconds: float) -> bool:
	var share: float = fposmod(clock / day_seconds, 1.0)

	return share > SET_OFF and share < _stop_share()


static func _stop_share() -> float:
	return SkyClock.SUNSET - SET_OFF


func _gone(clock: float, day_seconds: float) -> float:
	var span: float = _stop_share() - SET_OFF
	var today: float = clampf(fposmod(clock / day_seconds, 1.0) - SET_OFF, 0.0, span)

	return _start + speed * day_seconds * (floorf(clock / day_seconds) * span + today)


static func _reach_of(road: RoadLine) -> float:
	return road.length - MARGIN * 2.0
