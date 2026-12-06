class_name GroundGait
extends RefCounted
## Como o jogador anda no chão sem cara de boneco. A velocidade segue o pedido como uma mola
## criticamente amortecida (a SmoothDamp de sempre): a aceleração nasce e morre aos poucos, sem
## tranco no corpo nem na inclinação, nunca passa do ponto e não depende da taxa de quadros. Frear
## é um pouco mais lento que arrancar, para o corpo assentar em vez de travar. As pernas trocam de
## passo pela velocidade real, não pela tecla: pedindo passo, saem do descanso só com o corpo já
## andando; soltando, seguem no passo que vinha (o ritmo acompanha a freada) até STOP_SPEED_SHARE
## da velocidade dele, quando o corpo ainda anda o bastante para a cabeça voltar de pé sem ir para
## trás.

const START_SMOOTH_SECONDS: float = 0.12
const STOP_SMOOTH_SECONDS: float = 0.18
const MOVE_START_SPEED: float = 0.2
const STOP_SPEED_SHARE: float = 0.7
## Arrancando e freando, o ciclo segue a velocidade real dentro desta faixa do ritmo cheio.
const MIN_STRIDE_PACE: float = 0.35
const MAX_STRIDE_PACE: float = 1.15

## O passo que as pernas mostram (IDLE, WALK, RUN ou SPRINT).
var gait: PlayerController.Stance = PlayerController.Stance.IDLE

var _acceleration: Vector3 = Vector3.ZERO


## O passo que as teclas pedem, sem olhar para golpe nem para o chão.
static func asked_by(input_vector: Vector2, can_sprint: bool = true) -> PlayerController.Stance:
	if input_vector.is_zero_approx():
		return PlayerController.Stance.IDLE

	if can_sprint and Input.is_action_pressed(&"sprint"):
		return PlayerController.Stance.SPRINT

	if Input.is_action_pressed(&"walk"):
		return PlayerController.Stance.WALK

	return PlayerController.Stance.RUN


## Ritmo do ciclo de stance para o pé não patinar com o corpo a ground_speed; 0 = postura sem ciclo.
static func stride_pace(stance: PlayerController.Stance, ground_speed: float) -> float:
	var full_pace: float = PlayerController.ANIMATION_SPEED_BY_STANCE.get(stance, 0.0)
	var full_speed: float = PlayerController.SPEED_BY_STANCE.get(stance, 0.0)
	var speed_share: float = ground_speed / maxf(full_speed, 0.01)

	return full_pace * clampf(speed_share, MIN_STRIDE_PACE, MAX_STRIDE_PACE)


## Velocidade deitada um passo de física mais perto de target (as duas sem Y).
func smooth_velocity(current: Vector3, target: Vector3, delta: float) -> Vector3:
	var is_braking: bool = target.length_squared() < current.length_squared()
	var smooth_seconds: float = STOP_SMOOTH_SECONDS if is_braking else START_SMOOTH_SECONDS
	var stiffness: float = 2.0 / smooth_seconds
	var step: float = stiffness * delta
	var damping: float = 1.0 / (1.0 + step + 0.48 * step * step + 0.235 * step * step * step)
	var offset: Vector3 = current - target
	var pull: Vector3 = (_acceleration + stiffness * offset) * delta

	_acceleration = (_acceleration - stiffness * pull) * damping

	return target + (offset + pull) * damping


## No ar a mola não vale: volta do zero ao pousar.
func leave_ground() -> void:
	_acceleration = Vector3.ZERO


## O passo das pernas com o pedido travel_stance e a velocidade real ground_speed.
func choose(travel_stance: PlayerController.Stance, ground_speed: float) -> PlayerController.Stance:
	var stop_speed: float = PlayerController.SPEED_BY_STANCE.get(gait, 0.0) * STOP_SPEED_SHARE

	if travel_stance != PlayerController.Stance.IDLE and ground_speed > MOVE_START_SPEED:
		gait = travel_stance
	elif travel_stance == PlayerController.Stance.IDLE and ground_speed < stop_speed:
		gait = PlayerController.Stance.IDLE

	return gait
