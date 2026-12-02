class_name CleaveHearing
extends Node
## O sufoco de desenhar o corte: enquanto ele carrega, a música e o ambiente somem atrás de um
## passa-baixa, como debaixo d'água, e sobra só o zunido da carga (no barramento de Efeitos). Quando
## a lâmina sai tudo continua preso mais HOLD_SECONDS, para o golpe cair no silêncio, e volta
## devagar. Um valor só, de 0 (aberto) a 1 (sufocado), move o filtro e o volume dos dois
## barramentos. Corre no tempo real: a parada do mundo no golpe não estica o silêncio.

const BUSES: Array[StringName] = [&"Music", &"Ambient"]
const CHOKE_FROM_SECONDS: float = 0.12
const CLOSE_SECONDS: float = 0.3
const HOLD_SECONDS: float = 0.5
const RETURN_SECONDS: float = 1.6
const CHOKED_HZ: float = 180.0
const OPEN_HZ: float = 20000.0
const CHOKED_DB: float = -42.0

var _spell: CleaveSpell
var _amount: float = 0.0
var _hold_left: float = 0.0
var _filters: Array[AudioEffectLowPassFilter] = []
var _amplifiers: Array[AudioEffectAmplify] = []


func _ready() -> void:
	for _bus in BUSES:
		_filters.append(AudioEffectLowPassFilter.new())
		_amplifiers.append(AudioEffectAmplify.new())

	set_process(false)


func _process(delta: float) -> void:
	var real_delta: float = delta / maxf(Engine.time_scale, ExplosionHearing.MIN_TIME_SCALE)
	var is_drawing: bool = _spell.is_charging and _spell.charge_seconds >= CHOKE_FROM_SECONDS
	var is_choked: bool = is_drawing or _hold_left > 0.0
	var seconds: float = CLOSE_SECONDS if is_choked else RETURN_SECONDS

	_hold_left -= real_delta
	_amount = move_toward(_amount, float(is_choked), real_delta / seconds)
	_apply()

	if _amount == 0.0 and not _spell.is_charging:
		_free_buses()


func _exit_tree() -> void:
	_free_buses()


func listen_to(spell: CleaveSpell) -> void:
	_spell = spell
	spell.charge_started.connect(_on_charge_started)
	spell.released.connect(_on_released)


## 0 (tudo aberto) a 1 (sufocado).
func choke_amount() -> float:
	return _amount


static func cutoff_hz_for(amount: float) -> float:
	return OPEN_HZ * pow(CHOKED_HZ / OPEN_HZ, clampf(amount, 0.0, 1.0))


func _on_charge_started() -> void:
	if is_processing():
		return

	for index in BUSES.size():
		_attach(BUSES[index], _filters[index])
		_attach(BUSES[index], _amplifiers[index])

	_apply()
	set_process(true)


func _on_released(_energy: float) -> void:
	_hold_left = CleaveSpell.SWEEP_SECONDS + HOLD_SECONDS if _amount > 0.0 else 0.0


func _apply() -> void:
	for index in BUSES.size():
		_filters[index].cutoff_hz = cutoff_hz_for(_amount)
		_amplifiers[index].volume_db = CHOKED_DB * _amount * _amount


func _free_buses() -> void:
	set_process(false)

	for index in BUSES.size():
		_detach(BUSES[index], _filters[index])
		_detach(BUSES[index], _amplifiers[index])


static func _attach(bus: StringName, effect: AudioEffect) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus)

	if bus_index >= 0:
		AudioServer.add_bus_effect(bus_index, effect)


static func _detach(bus: StringName, effect: AudioEffect) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus)

	for effect_index in AudioServer.get_bus_effect_count(bus_index) if bus_index >= 0 else 0:
		if AudioServer.get_bus_effect(bus_index, effect_index) == effect:
			AudioServer.remove_bus_effect(bus_index, effect_index)

			return
