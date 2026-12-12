class_name FallRescue
extends Node
## Rede de segurança contra cair do mapa: com o jogador a pé (nem montado nem voando) caindo sem
## chão por mais de rescue_after_seconds, ele volta parado ao último chão firme em que pisou (o
## lugar de onde apeou ou parou de voar não conta: pode ser no ar). A queda que o dono
## viu depois de apear da mula não teve a causa achada; isto garante que não se perde o jogo.

## Nenhuma queda de verdade no mundo dura isso (8 s de queda livre são uns 300 m).
@export var rescue_after_seconds: float = 8.0
@export var player: PlayerController

var _last_ground: Vector3 = Vector3.ZERO
var _has_ground: bool = false
var _falling_seconds: float = 0.0


func _physics_process(delta: float) -> void:
	var is_carried: bool = player.is_riding() or player.is_flying

	if is_carried:
		_falling_seconds = 0.0

		return

	if player.is_on_floor():
		_falling_seconds = 0.0
		_last_ground = player.global_position
		_has_ground = true

		return

	_falling_seconds += delta

	if _falling_seconds >= rescue_after_seconds and _has_ground:
		rescue()


## Põe o jogador parado em cima do último chão firme.
func rescue() -> void:
	player.velocity = Vector3.ZERO
	player.global_position = _last_ground + Vector3.UP * 0.5
	_falling_seconds = 0.0
