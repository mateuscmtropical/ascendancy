class_name BogDive
extends RefCounted
## O mergulho do Mire (BossHazards, "dives"): ele vira poça, corre rente ao chão para debaixo do
## herói com as espadas de fora, como barbatana, para, e o anel do tamanho do bote aparece. Dali
## até o bote é o tempo de sair. Referência: o Digger de Monster Hunter, a barbatana na areia que
## diz onde ele está. Números do Claude.

const RIPPLE_SECONDS: float = 0.24
const SPLASH: AudioStream = preload("res://art/audio/creatures/creature_slime_windup.tres")
const LOUD: float = 40.0
const RIPPLE_HEIGHT: float = 0.9

var _boss: Boss
## [do segundo, ao segundo, metros por segundo].
var _span: Vector3
var _strike: Vector4
var _ripples: int = 0
var _has_locked: bool = false


func _init(boss: Boss, info: Dictionary) -> void:
	_boss = boss
	_span = info["dives"]
	_strike = info["strikes"][0]


func advance(clock: float, delta: float) -> void:
	if clock < _span.x:
		return

	_boss.is_sunk = clock < _strike.x

	if clock < _span.y:
		_glide(clock, delta)
	elif not _has_locked:
		_has_locked = true
		WarnRing.lay(
			_boss.get_parent(), _boss.global_position, _strike.z, maxf(_strike.x - clock, 0.1)
		)


## O golpe acabou ou foi cortado.
func surface() -> void:
	_boss.is_sunk = false


func _glide(clock: float, delta: float) -> void:
	var to_prey: Vector3 = (_boss.prey.global_position - _boss.global_position) * Vector3(1, 0, 1)
	var step: Vector3 = to_prey.limit_length(_span.z * delta)

	_boss.global_position += CreatureShape.slide_past_walls(_boss, step)

	if clock >= _span.x + _ripples * RIPPLE_SECONDS:
		_ripples += 1
		FallDust.burst(_boss.get_parent(), _boss.global_position, RIPPLE_HEIGHT)
		Destruction.play_sound_at(SPLASH, _boss.global_position, LOUD, _boss)
