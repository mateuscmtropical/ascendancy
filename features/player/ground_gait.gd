class_name GroundGait
extends RefCounted
## Como o jogador anda no chão sem cara de boneco. A velocidade segue o pedido como uma mola
## criticamente amortecida (a SmoothDamp de sempre): a aceleração nasce e morre aos poucos, sem
## tranco no corpo nem na inclinação, nunca passa do ponto e não depende da taxa de quadros. Frear
## é mais rápido que arrancar (pedido do dono, 26/12; números em MotionTuning). As pernas trocam de
## passo pela velocidade real, não pela tecla: pedindo passo, saem do descanso só com o corpo já
## andando; soltando, assentam já no começo da freada (STOP_SPEED_SHARE da velocidade do passo),
## enquanto o corpo ainda anda o bastante para a cabeça voltar de pé sem ir para trás.

const MOVE_START_SPEED: float = 0.2
const STOP_SPEED_SHARE: float = 0.95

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


## Horizontal travel achieved by the last physics step. Walking into an uphill collision can
## cover less ground than velocity asks for; movement supplied by a floor is not a stride.
static func travelled_velocity(body: CharacterBody3D) -> Vector3:
	var travel: Vector3 = body.get_real_velocity()

	if body.is_on_floor():
		travel -= body.get_platform_velocity()

	return Vector3(travel.x, 0.0, travel.z)


## Ritmo do ciclo de stance (no clipe clip) para o pé não patinar com o corpo a ground_speed; 0 =
## postura sem ciclo.
static func stride_pace(
	stance: PlayerController.Stance, ground_speed: float, clip: StringName = &""
) -> float:
	return StrideTree.pace_at(stance, ground_speed, clip)


## Velocidade deitada um passo de física mais perto de target (as duas sem Y).
func smooth_velocity(current: Vector3, target: Vector3, delta: float) -> Vector3:
	var is_braking: bool = target.length_squared() < current.length_squared()
	var smooth_seconds: float = (
		HeroMotion.TUNING.stop_seconds if is_braking else HeroMotion.TUNING.start_seconds
	)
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
