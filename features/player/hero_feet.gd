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
const RESTING: Array[PlayerController.Stance] = [
	PlayerController.Stance.IDLE, PlayerController.Stance.GUARD
]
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
## In a blow, a foot leaves for the stance of the strike this long (s) before it, standing too: the
## weight comes down with the blade.
const ARRIVAL_SECONDS: float = 0.12
## Once they left for the strike, no other step starts until this long (s) after it.
const STRIKING_SECONDS: float = 0.1
## The body leans into a blow in full at this speed (m/s).
const DRIVE_SPEED: float = 5.0
## Coming back from a blow that nothing follows, this long (s) after its strike, the steps are
## slower and lower: one step from the lunge to the guard instead of two hurried ones.
const RECOVERY_SECONDS: float = 0.22
const RECOVERY_HASTE: float = 1.6
const RECOVERY_LIFT: float = 0.6
## In the clips that make their own steps (FlowClips), a foot this high (m) over the ground has left
## it, and goes with the clip this fast (per second), at STEPS_FASTEST (m/s) at most.
const STEPS_OVER: float = 0.015
const STEPS_FOLLOW: float = 26.0
const STEPS_FASTEST: float = 17.0
## Their lunges are deep and their trunk leans by itself: the hips sink no more than this (m) for a
## foot out of reach, and the body leans this part of what it would into a blow on the move.
const STEPS_SINK: float = 0.08
const STEPS_DRIVE: float = 0.35
## On the run he comes up this much (m) between two of their lunges, or he would run on bent knees;
## at the strike, and this long (s) around it (from, to), he is all the way down.
const RIDE: float = 0.14
const RIDE_SPEED: float = 3.0
const DOWN_SECONDS: Vector2 = Vector2(0.03, 0.17)
## The foot that ends a run comes down this long (s) before the blow lands, and slides from then on.
const SKID_SECONDS: float = 0.05

## Round a locked enemy his whole body goes with the legs (StrideTurn): of their turn the hips take
## this and the feet the rest, and the chest keeps this much of that of the hips. Aiming a spell, or
## an arrow, the chest stays on the aim.
const HIP_SHARE: float = 0.62
const CHEST_KEPT: float = 0.5
## With a great sword his right side is already behind: going to that side the legs turn under him
## and the chest stays, or he would show the enemy his back; to the other, the chest comes round.
const TURNED_HIP_SHARE: float = 0.35
const GREAT_CHEST_KEPT: float = 0.9
const TURNED_CHEST_KEPT: float = -0.4
## How much (rad) the chest comes up from the lean of the clip when he walks or runs backward.
const UPRIGHT: Dictionary[PlayerController.Stance, float] = {
	PlayerController.Stance.WALK: 0.08, PlayerController.Stance.RUN: 0.24
}

## The moves between two steps, that nail and drag the feet themselves.
var shift: MoveShift = MoveShift.new()

var _last_stance: PlayerController.Stance = PlayerController.Stance.IDLE
var _is_arriving: bool = false
var _cached_skeleton: Skeleton3D
var _cached_feet: Footwork


## The feet of that body, under every other layer of its skeleton; made on the first use (a new
## body is another skeleton).
static func of(model: CharacterModel) -> Footwork:
	var skeleton: Skeleton3D = model.skeleton()
	var feet: Footwork = skeleton.get_node_or_null(NODE) as Footwork

	if feet == null:
		feet = Footwork.new()
		feet.name = String(NODE)
		feet.strides = true
		feet.leans_alone = true
		feet.stride = StrideTurn.new()
		feet.breath = BattleBreath.new()
		feet.strike = StrikeShape.new()
		feet.hit = HitBend.new()
		feet.points = PointGuard.new()
		feet.points.body = model

		# The feet come last: whatever the trunk and the hips do, they stay on the ground. After them
		# only the points of the blades, that go down with the hips.
		for layer: Node in [feet.points, feet, feet.hit, feet.strike, feet.stride, feet.breath]:
			skeleton.add_child(layer)
			skeleton.move_child(layer, 0)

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
	velocity: Vector3,
	delta: float,
	ground: Node3D = null
) -> void:
	var feet: Footwork = _feet_of(model)
	var is_flying_kick: bool = (
		fighter.is_attacking() and fighter.current_attack() == UnarmedFighter.Attack.KICK
	)

	if (
		FAST.has(_last_stance)
		and stance in [PlayerController.Stance.IDLE, PlayerController.Stance.GUARD]
		and not shift.is_on()
	):
		sway.brake(FAST[_last_stance])

	_last_stance = stance
	_show_flourish(fighter, model)
	feet.clip_steps.is_on = FlowClips.has(model.current_animation())
	# the ground is as far under the skeleton as the body is held over it (SoleLevel), and that takes
	# as long as the blend: by the level of the clip, the feet of the guard before it were in the air
	feet.clip_steps.lifted = (
		STEPS_OVER - model.skeleton().global_position.y + model.global_position.y
	)
	feet.clip_steps.follow = STEPS_FOLLOW
	feet.clip_steps.fastest = STEPS_FASTEST if feet.clip_steps.is_on else INF
	feet.deepest = STEPS_SINK if feet.clip_steps.is_on else Footwork.MAX_SINK
	feet.ground = ground
	feet.lowest = model.global_position.y + SoleLevel.HOUSE_BALL
	feet.velocity = velocity
	feet.is_spinning = absf(model.flourish_yaw) > 0.0 or _is_turning(fighter)
	feet.skids = _is_skidding(fighter, model, velocity)

	feet.points.is_on_ground = fighter.runner == null or fighter.runner.is_on_floor()
	feet.breath.tire(delta, fighter.is_attacking())
	feet.breath.is_resting = stance in RESTING and not fighter.is_attacking()
	feet.strike.follow(fighter)
	sway.drive = _drive(fighter, model, velocity)
	sway.drive *= STEPS_DRIVE if feet.clip_steps.is_on else 1.0
	_arrive(fighter, feet)
	_plan_lunge(fighter, model, feet, delta)

	if shift.has_feet():
		feet.release()
	elif HOLDING.has(stance) and not fighter.is_plunging() and not is_flying_kick:
		feet.hold()
	else:
		feet.release()


## The body goes where the legs go while the eyes keep the locked enemy in front (StrideTurn).
## is_aiming: the chest holds a spell on it.
func turn_stride(
	stance: PlayerController.Stance,
	model: CharacterModel,
	velocity: Vector3,
	is_locked: bool,
	is_aiming: bool = false
) -> void:
	var is_circling: bool = (
		stance in WALKING and (is_locked or is_aiming) and velocity.length() > MIN_SPEED
	)
	var way: float = StrideTurn.angle_from(model.global_basis.z, velocity) if is_circling else 0.0
	var stride: StrideTurn = _feet_of(model).stride
	var side: float = way if absf(way) < StrideTurn.BACKWARD_ANGLE else wrapf(way + PI, -PI, PI)
	var is_great: bool = String(model.current_animation()).begins_with(GreatPoses.LIBRARY)

	stride.hip_share = HIP_SHARE
	stride.chest_kept = GREAT_CHEST_KEPT if is_great else CHEST_KEPT

	if is_great and side < 0.0:
		stride.hip_share = TURNED_HIP_SHARE
		stride.chest_kept = TURNED_CHEST_KEPT

	stride.upright = UPRIGHT.get(stance, 0.0) if is_circling else 0.0

	if is_aiming:
		stride.chest_kept = 0.0

	stride.travel(way)


## A passada do ciclo de andar segue a velocidade do corpo (sem pé patinando na arrancada) e
## avisa o som dos passos de onde o ciclo está, para o passo soar quando o pé pisa.
func pace_stride(
	stance: PlayerController.Stance,
	model: CharacterModel,
	velocity: Vector3,
	footsteps: FootstepPlayer
) -> void:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var pace: float = GroundGait.stride_pace(stance, speed, model.current_animation())
	var is_backward: bool = _feet_of(model).stride.is_backward

	if pace == 0.0 or not MoveShift.is_passing(model, model.current_animation()):
		footsteps.stride_phase = FootstepPlayer.NO_STRIDE

		return

	model.pace_animation(-pace if is_backward else pace)
	footsteps.stride_phase = model.animation_phase()

	# Empurrando uma parede ele não sai do lugar: nada pisa.
	if speed < GroundGait.MOVE_START_SPEED:
		footsteps.stride_phase = FootstepPlayer.NO_STRIDE
	elif is_backward:
		footsteps.stride_phase = 1.0 - footsteps.stride_phase


func _feet_of(model: CharacterModel) -> Footwork:
	var skeleton: Skeleton3D = model.skeleton()

	if skeleton == _cached_skeleton and is_instance_valid(_cached_feet):
		return _cached_feet

	_cached_skeleton = skeleton
	_cached_feet = of(model)

	return _cached_feet


## How much the travel of the blow of now asks the body to lean forward.
func _drive(fighter: UnarmedFighter, model: CharacterModel, velocity: Vector3) -> float:
	if not fighter.is_attacking() or fighter.is_plunging():
		return 0.0

	return clampf(velocity.dot(model.global_basis.z.normalized()) / DRIVE_SPEED, 0.0, 1.0)


func _arrive(fighter: UnarmedFighter, feet: Footwork) -> void:
	var move: UnarmedFighter.Move = fighter.current_move()
	var pace: float = fighter.animation_speed_of(move)
	var left: float = INF
	var is_recovering: bool

	if fighter.is_attacking() and pace > 0.0:
		left = (UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move] - fighter.move_seconds()) / pace

	is_recovering = fighter.is_attacking() and _is_past_strike(fighter, move, pace)
	feet.haste = RECOVERY_HASTE if is_recovering else 1.0
	feet.lift = RECOVERY_LIFT if is_recovering else 1.0
	feet.rooted.is_on = (
		fighter.is_attacking()
		and not is_recovering
		and feet.velocity.length() < MIN_SPEED
		and not feet.is_spinning
		and not feet.clip_steps.is_on
	)

	feet.rooted.is_striking = (
		feet.rooted.is_on and left < ARRIVAL_SECONDS and left > -STRIKING_SECONDS
	)

	# Who steps by the clip lands by it too; only the way the body goes takes another step.
	if left > 0.0 and left < ARRIVAL_SECONDS and not _is_arriving:
		if feet.velocity.length() > MIN_SPEED or not feet.clip_steps.is_on:
			feet.arrive(left, feet.velocity.length() > MIN_SPEED)

	_is_arriving = left > 0.0 and left < ARRIVAL_SECONDS


## Where the lunge of the blow of now takes the body, for the feet to be there when it lands.
func _plan_lunge(
	fighter: UnarmedFighter, model: CharacterModel, feet: Footwork, delta: float
) -> void:
	var move: UnarmedFighter.Move = fighter.current_move()
	var pace: float = maxf(fighter.animation_speed_of(move), 0.01)
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move]
	var forward: Vector3 = model.global_basis.z.normalized()
	# with the direction let go in the middle of a cut he runs on for a while, and so do his feet
	var is_running_on: bool = (
		feet.velocity.length() - BlowStep.speed(fighter, delta) > Footwork.STRIDE_SPEED
	)

	feet.lunge.seconds = (strike - fighter.move_seconds()) / pace
	feet.lunge.whole = strike / pace
	feet.lunge.ahead = forward * BlowStep.left(fighter)
	feet.lunge.own = FlowClips.steps_of(fighter.animation_of(move))
	feet.lunge.is_on = (
		feet.clip_steps.is_on
		and fighter.is_attacking()
		and not fighter.is_on_the_move
		and not is_running_on
	)
	feet.ride = 0.0

	if feet.clip_steps.is_on and fighter.is_attacking():
		feet.ride = RIDE * minf(feet.velocity.length() / RIDE_SPEED, 1.0)
		feet.ride *= smoothstep(DOWN_SECONDS.x, DOWN_SECONDS.y, absf(feet.lunge.seconds))


## The body still goes with what it had of a run or of a dodge, in the lunge that ends it.
static func _is_skidding(fighter: UnarmedFighter, model: CharacterModel, velocity: Vector3) -> bool:
	var move: UnarmedFighter.Move = fighter.current_move()
	var left: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move] - fighter.move_seconds()
	var is_out_of_a_run: bool = FighterMoves.RUNNING_MOVES.has(move) and left < SKID_SECONDS

	return (
		fighter.is_attacking()
		and FlowClips.has(model.current_animation())
		and velocity.length() > MIN_SPEED
		and (is_out_of_a_run or FighterMoves.ROLL_MOVES.has(move))
	)


## The clip itself takes the body round before it strikes.
static func _is_turning(fighter: UnarmedFighter) -> bool:
	var move: UnarmedFighter.Move = fighter.current_move()

	return (
		fighter.is_attacking()
		and FlowClips.turns_by_itself(fighter.animation_of(move))
		and fighter.move_seconds() < UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move]
	)


static func _is_past_strike(
	fighter: UnarmedFighter, move: UnarmedFighter.Move, pace: float
) -> bool:
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move]

	return pace > 0.0 and (fighter.move_seconds() - strike) / pace > RECOVERY_SECONDS


func _show_flourish(fighter: UnarmedFighter, model: CharacterModel) -> void:
	var move: UnarmedFighter.Move = fighter.current_move()
	var pace: float = fighter.animation_speed_of(move)
	var is_shown: bool = fighter.is_attacking() and pace > 0.0
	var seconds: float = fighter.move_seconds() / pace if is_shown else 0.0
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move] / pace if is_shown else 0.0
	var is_rightward: bool = BlowFlourish.is_rightward(fighter)

	if FlowClips.turns_by_itself(fighter.animation_of(move)):
		model.flourish_yaw = 0.0

		return

	model.flourish_yaw = (
		BlowFlourish.yaw(fighter.flourish, seconds, strike, is_rightward) if is_shown else 0.0
	)

	if is_shown and TidewakeMove.applies(fighter) and TidewakeMove.HEAVY.has(move):
		model.flourish_yaw = TidewakeMove.spin(seconds / strike)
