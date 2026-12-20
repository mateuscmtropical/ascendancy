class_name SoldierDrill
extends Node
## O treino de dois soldados frente a frente: um corta, o outro apara no escudo, e a cada três
## trocas invertem. O corte e a aparada são os clipes do jogador.

const GUARD: StringName = &"melee/Sword_Idle"
const CUT: StringName = &"melee/Slash_Diagonal"
const PARRY: StringName = &"melee/Shield_Hit"
const BLOWS_A_TURN: int = 3
## Segundos entre um corte e o outro, e do começo do corte até a lâmina chegar no escudo. Números
## do Claude.
const BEAT_SECONDS: float = 2.4
const CONTACT_SECONDS: float = 0.42
const RECOVER_SECONDS: float = 1.5
const BLEND_SECONDS: float = 0.12

var pair: Array[PostSoldier] = []

var _blows: int = 0
var _clock: float = 0.0
## O que ainda falta nesta troca, na ordem: (segundo, o que fazer).
var _pending: Array[Array] = []


func _process(delta: float) -> void:
	_clock += delta

	if _pending.is_empty():
		_next_blow()

	if _clock >= _pending[0][0]:
		(_pending.pop_front()[1] as Callable).call()


## Quem corta nesta troca (0 ou 1).
static func striker_of(blow: int) -> int:
	@warning_ignore("integer_division")
	return (blow / BLOWS_A_TURN) % 2


func _next_blow() -> void:
	var striker: PostSoldier = pair[striker_of(_blows)]
	var other: PostSoldier = pair[1 - striker_of(_blows)]

	_clock = 0.0
	_blows += 1
	_pending = [
		[0.0, _play.bind(striker, CUT)],
		[CONTACT_SECONDS, _play.bind(other, PARRY)],
		[RECOVER_SECONDS, _play.bind(striker, GUARD)],
		[RECOVER_SECONDS, _play.bind(other, GUARD)],
		[BEAT_SECONDS, func() -> void: pass],
	]


func _play(soldier: PostSoldier, clip: StringName) -> void:
	soldier.model().play_animation(clip, 1.0, BLEND_SECONDS)
