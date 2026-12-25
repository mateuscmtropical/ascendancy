class_name HeroFeet
extends RefCounted
## When the hero's feet hold the ground (Footwork) and when they are the clip's: standing, on guard
## and in a blow they hold it, so a run that ends brakes on its feet and a turn in place is made of
## steps; walking, running and in the air the clip has them. Also shows the turn of the
## blow of now (BlowFlourish) on the body.

const NODE: NodePath = ^"Footwork"
const HOLDING: Dictionary[PlayerController.Stance, bool] = {
	PlayerController.Stance.IDLE: true,
	PlayerController.Stance.GUARD: true,
	PlayerController.Stance.ATTACK: true,
	PlayerController.Stance.BLOCK: true,
}
const WALKING: Array[PlayerController.Stance] = [
	PlayerController.Stance.WALK, PlayerController.Stance.RUN
]
## How much the knees sink when the body stops from each step (BodySway.brake).
const FAST: Dictionary[PlayerController.Stance, float] = {
	PlayerController.Stance.RUN: 0.45, PlayerController.Stance.SPRINT: 0.8
}
## Turning back at more than this (m/s), further than this from the way he goes (cosine).
const BRAKE_SPEED: float = 1.4
const BRAKE_COSINE: float = -0.6
## Slower than this (m/s) the way of the travel says nothing.
const MIN_SPEED: float = 0.4

var _last_stance: PlayerController.Stance = PlayerController.Stance.IDLE


## The feet of that body, under every other layer of its skeleton; made on the first use (a new
## body is another skeleton).
static func of(model: CharacterModel) -> Footwork:
	var skeleton: Skeleton3D = model.skeleton()
	var feet: Footwork = skeleton.get_node_or_null(NODE) as Footwork

	if feet == null:
		feet = Footwork.new()
		feet.name = String(NODE)
		feet.stride = StrideTurn.new()
		skeleton.add_child(feet)
		skeleton.move_child(feet, 0)
		skeleton.add_child(feet.stride)
		skeleton.move_child(feet.stride, 0)

	return feet


## Asked to run back the way he came, the hero brakes on his feet before he turns.
static func brakes_to_turn(velocity: Vector3, asked: Vector3) -> bool:
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z)

	return (
		flat.length() > BRAKE_SPEED
		and not asked.is_zero_approx()
		and flat.normalized().dot(asked.normalized()) < BRAKE_COSINE
	)


func follow(
	stance: PlayerController.Stance,
	fighter: UnarmedFighter,
	model: CharacterModel,
	sway: BodySway,
	velocity: Vector3
) -> void:
	var feet: Footwork = of(model)
	var is_flying_kick: bool = (
		fighter.is_attacking() and fighter.current_attack() == UnarmedFighter.Attack.KICK
	)

	if (
		FAST.has(_last_stance)
		and stance in [PlayerController.Stance.IDLE, PlayerController.Stance.GUARD]
	):
		sway.brake(FAST[_last_stance])

	_last_stance = stance
	_show_flourish(fighter, model)
	feet.velocity = velocity
	feet.is_spinning = absf(model.flourish_yaw) > 0.0

	if HOLDING.has(stance) and not fighter.is_plunging() and not is_flying_kick:
		feet.hold()
	else:
		feet.release()


## The hips go where the body goes while the chest keeps the locked enemy in front (StrideTurn).
func turn_stride(
	stance: PlayerController.Stance, model: CharacterModel, velocity: Vector3, is_locked: bool
) -> void:
	var is_circling: bool = stance in WALKING and is_locked and velocity.length() > MIN_SPEED
	var way: float = StrideTurn.angle_from(model.global_basis.z, velocity) if is_circling else 0.0

	of(model).stride.travel(way)


## A passada do ciclo de andar segue a velocidade do corpo (sem pé patinando na arrancada) e
## avisa o som dos passos de onde o ciclo está, para o passo soar quando o pé pisa.
func pace_stride(
	stance: PlayerController.Stance,
	model: CharacterModel,
	velocity: Vector3,
	footsteps: FootstepPlayer
) -> void:
	var pace: float = GroundGait.stride_pace(stance, Vector2(velocity.x, velocity.z).length())
	var is_backward: bool = of(model).stride.is_backward

	if pace == 0.0:
		footsteps.stride_phase = FootstepPlayer.NO_STRIDE

		return

	model.pace_animation(-pace if is_backward else pace)
	footsteps.stride_phase = model.animation_phase()

	if is_backward:
		footsteps.stride_phase = 1.0 - footsteps.stride_phase


func _show_flourish(fighter: UnarmedFighter, model: CharacterModel) -> void:
	var move: UnarmedFighter.Move = fighter.current_move()
	var pace: float = fighter.animation_speed_of(move)
	var is_shown: bool = fighter.is_attacking() and pace > 0.0
	var seconds: float = fighter.move_seconds() / pace if is_shown else 0.0
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move] / pace if is_shown else 0.0
	var is_rightward: bool = BlowFlourish.is_rightward(fighter)

	model.flourish_yaw = (
		BlowFlourish.yaw(fighter.flourish, seconds, strike, is_rightward) if is_shown else 0.0
	)
