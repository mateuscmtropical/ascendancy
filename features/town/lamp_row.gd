class_name LampRow
extends Node3D
## Luzes de rua que acendem uma depois da outra, na ordem em que foram dadas, conforme a noite chega
## (DayNightCycle.lamp_amount), e apagam na ordem contrária de manhã.

## Parte da noite que chega em que a última começa a acender, e quanto cada uma leva.
const LAST_START: float = 0.8
const RISE: float = 0.12

var _lamps: Array[OmniLight3D]
var _day_night: DayNightCycle
var _energy: Array[float] = []
var _shown: float = -1.0


func _init(lamps: Array[OmniLight3D], day_night: DayNightCycle) -> void:
	name = "LampRow"
	_lamps = lamps
	_day_night = day_night

	for lamp in lamps:
		_energy.append(lamp.light_energy)
		add_child(lamp)

	light_up(0.0)


func _process(_delta: float) -> void:
	if _day_night != null and not is_equal_approx(_day_night.lamp_amount(), _shown):
		light_up(_day_night.lamp_amount())


## amount: 0 de dia, 1 na noite fechada.
func light_up(amount: float) -> void:
	_shown = amount

	for index in _lamps.size():
		var share: float = share_of(index, _lamps.size(), amount)

		_lamps[index].light_energy = _energy[index] * share
		_lamps[index].visible = share > 0.01


## Quanto a luz index de count já acendeu.
static func share_of(index: int, count: int, amount: float) -> float:
	var start: float = LAST_START * index / maxi(count - 1, 1)

	return smoothstep(start, start + RISE, amount)
