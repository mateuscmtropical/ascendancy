class_name FireballHearing
extends Node
## Abre espaço para o estouro da bola de fogo de carga cheia: a música e o ambiente baixam DIP_DB
## na batida, ficam HOLD_SECONDS e voltam em RETURN_SECONDS. A fraca e a média não mexem em nada.

const DIP_DB: float = -9.0
const HOLD_SECONDS: float = 1.0
const RETURN_SECONDS: float = 1.2

var _seconds: float = 0.0
var _amplifiers: Array[AudioEffectAmplify] = []


func _ready() -> void:
	for _bus in CleaveHearing.BUSES:
		_amplifiers.append(AudioEffectAmplify.new())

	set_process(false)


func _process(delta: float) -> void:
	_seconds += delta

	for amplifier in _amplifiers:
		amplifier.volume_db = dip_db_at(_seconds)

	if _seconds >= HOLD_SECONDS + RETURN_SECONDS:
		_free_buses()


func _exit_tree() -> void:
	_free_buses()


func listen_to(spell: FireballSpell) -> void:
	spell.exploded.connect(_on_exploded)


## Quanto a música e o ambiente estão abaixo do normal (dB), seconds depois do estouro.
static func dip_db_at(seconds: float) -> float:
	return DIP_DB * (1.0 - clampf((seconds - HOLD_SECONDS) / RETURN_SECONDS, 0.0, 1.0))


func _on_exploded(impact: Impact) -> void:
	var charge: float = FireballSpell.charge_for(impact.energy)

	if FireballSounds.tier_for(charge) != FireballSounds.Tier.FULL:
		return

	_seconds = 0.0

	if is_processing():
		return

	for index in _amplifiers.size():
		_amplifiers[index].volume_db = DIP_DB
		CleaveHearing.attach(CleaveHearing.BUSES[index], _amplifiers[index])

	set_process(true)


func _free_buses() -> void:
	set_process(false)

	for index in _amplifiers.size():
		CleaveHearing.detach(CleaveHearing.BUSES[index], _amplifiers[index])
