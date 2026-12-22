class_name BlowStep
extends RefCounted
## The short step the body takes into a blow (owner, 2026-12-10): METERS from the start of the
## blow to its strike, toward the locked target, never on its own. A direction held does not ask
## for it: stepping then changed the scripted fights of test_creature_balance (the sword against
## five slimes went from under 15% of the health lost to 96%), and the difficulty is not to move.
## Only the blows whose clip lunges (the front foot goes out and the body follows it): a punch or
## a kick stands on planted feet, and stepped they would slide.

const METERS: float = 0.3
const LUNGING_ATTACKS: Array[UnarmedFighter.Attack] = [
	UnarmedFighter.Attack.SLASH,
	UnarmedFighter.Attack.BASH,
	UnarmedFighter.Attack.OFF_SLASH,
	UnarmedFighter.Attack.TWIN,
]
## A body going backward faster than this (m/s) is backing away: the step leaves it alone.
const RETREAT_SPEED: float = 0.1


## How fast (m/s) the blow of `fighter` steps the body forward now: METERS in all by the strike.
## `advanced` is the frame (s) the fighter's clock already ran (PlayerController advances it before
## it walks): the step covers the part of that frame's blow time that came before the strike, or
## the first frame of the blow never stepped (0.26 to 0.28 m of the 0.3, game log of 12/12) and
## the frame that crossed the strike stepped whole (0.315 m at 60 frames per second).
static func speed(fighter: UnarmedFighter, advanced: float = 0.0) -> float:
	var strike_seconds: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[fighter.current_move()]
	var is_asked: bool = fighter.aim_point.is_finite()
	var pace: float = fighter.animation_speed_of(fighter.current_move())
	var ended_at: float = fighter.move_seconds()
	var started_at: float = ended_at - advanced * pace
	var is_on_its_way: bool = fighter.is_attacking() and started_at < strike_seconds
	var lunges: bool = fighter.current_attack() in LUNGING_ATTACKS and not fighter.is_plunging()

	if not is_on_its_way or not lunges or not is_asked:
		return 0.0

	if advanced <= 0.0:
		return METERS * pace / strike_seconds

	var before_strike: float = minf(ended_at, strike_seconds) - maxf(started_at, 0.0)

	return METERS * maxf(before_strike, 0.0) / (strike_seconds * advanced)


## The ground velocity with the step in it: at least as fast along `forward` as the step. A body
## backing away is left alone, and so is one already walking faster. `advanced`: as in speed.
static func stepped(
	fighter: UnarmedFighter, ground_velocity: Vector3, forward: Vector3, advanced: float = 0.0
) -> Vector3:
	var flat: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var along: float = ground_velocity.dot(flat)

	if along < -RETREAT_SPEED:
		return ground_velocity

	return ground_velocity + flat * maxf(speed(fighter, advanced) - along, 0.0)
