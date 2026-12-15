class_name PlungeLegs
extends RefCounted
## As pernas do mergulho com a espada (comparação A18): no ar o corpo fica encolhido, joelhos
## por baixo dele, no instante TUCK_SECONDS do clipe (PLUNGE_TUCK de tools_src/sword_moves.py);
## nos últimos OPEN_SECONDS da queda o quadro anda até UnarmedFighter.PLUNGE_HOLD_SECONDS, onde a
## perna da frente já busca o chão, e o corpo pousa com os pés embaixo. Só a pose: o acerto segue
## contado do pouso pelo UnarmedFighter. Números do Claude, o dono não escolheu.

## O meio da pose encolhida do clipe (quadros 0 a PLUNGE_TUCK_END = 12, a 30 por segundo).
const TUCK_SECONDS: float = 6.0 / 30.0
## Quanto tempo de queda antes do chão as pernas levam para abrir.
const OPEN_SECONDS: float = 0.15
## Queda mais lenta que isto (m/s) não é queda: o corpo já está no chão ou subindo.
const MIN_FALL_SPEED: float = 0.01


## Segura o clipe do mergulho de `fighter` (parado no ar, ritmo 0) no instante que a queda de
## `body` pede.
static func hold(body: CharacterBody3D, model: CharacterModel, fighter: UnarmedFighter) -> void:
	var animation: StringName = fighter.animation_of(fighter.current_move())

	model.play_animation(animation, 0.0, 0.0, pose_seconds(body))


## O instante do clipe que o mergulho mostra faltando `seconds_to_ground` para o pouso.
static func pose_seconds_before(seconds_to_ground: float) -> float:
	var weight: float = clampf(seconds_to_ground / OPEN_SECONDS, 0.0, 1.0)

	return lerpf(UnarmedFighter.PLUNGE_HOLD_SECONDS, TUCK_SECONDS, weight)


## O instante do clipe para `body` caindo agora: quanto falta até o chão pela velocidade dele.
static func pose_seconds(body: CharacterBody3D) -> float:
	return pose_seconds_before(seconds_to_ground(body))


## Segundos até `body` tocar o chão na velocidade de agora; INF se o chão está além de
## OPEN_SECONDS (ou o corpo não cai).
static func seconds_to_ground(body: CharacterBody3D) -> float:
	var fall_speed: float = -body.velocity.y
	var collision: KinematicCollision3D = KinematicCollision3D.new()

	if fall_speed < MIN_FALL_SPEED:
		return INF

	if not body.test_move(
		body.global_transform, Vector3.DOWN * fall_speed * OPEN_SECONDS, collision
	):
		return INF

	return collision.get_travel().length() / fall_speed
