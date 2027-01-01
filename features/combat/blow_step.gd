class_name BlowStep
extends RefCounted
## The lunge of a blow struck standing: a short burst forward in the last instants before the
## strike, fast at first and braking to a stop on it, as long as the gap to the enemy (locked, or
## found by SoftAim) and never past ImpactTuning.lunge_most; with nobody ahead only a small step
## (owner, 26/12: melee must close small gaps instead of striking the air in place). A direction
## held is BlowTravel's business. A kick stands on its planted foot; stepped, it would slide.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const PLANTED: Array[UnarmedFighter.Attack] = [UnarmedFighter.Attack.KICK]
## A body going backward faster than this (m/s) is backing away: the step leaves it alone.
const RETREAT_SPEED: float = 0.1


## How far (m) a blow lunges at an enemy `distance` away (INF: nobody).
static func metres_to(distance: float, is_locked: bool) -> float:
	var gap: float = distance - TUNING.lunge_stand_off
	var least: float = TUNING.lunge_locked_least if is_locked else 0.0

	if distance == INF:
		return least if is_locked else TUNING.lunge_alone

	return clampf(gap, least, TUNING.lunge_most)


## How fast (m/s) the blow of `fighter` lunges now: fighter.lunge_metres in all by the strike.
## `advanced` is the frame (s) the fighter's clock already ran (PlayerController advances it before
## it walks): the lunge covers exactly the part of that frame that came before the strike.
static func speed(fighter: UnarmedFighter, advanced: float) -> float:
	var pace: float = fighter.animation_speed_of(fighter.current_move())
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[fighter.current_move()]
	var is_lunging: bool = (
		fighter.is_attacking()
		and not fighter.is_plunging()
		and fighter.current_attack() not in PLANTED
	)

	if not is_lunging or pace <= 0.0 or advanced <= 0.0:
		return 0.0

	var window: float = minf(strike / pace, TUNING.lunge_seconds)
	var now: float = 1.0 - (strike - fighter.move_seconds()) / pace / window
	var before: float = now - advanced / window

	return fighter.lunge_metres * (_covered_at(now) - _covered_at(before)) / advanced


## How far (m) the blow of `fighter` still has to lunge until its strike, for the feet to go there.
static func left(fighter: UnarmedFighter) -> float:
	var pace: float = maxf(fighter.animation_speed_of(fighter.current_move()), 0.01)
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[fighter.current_move()]
	var window: float = minf(strike / pace, TUNING.lunge_seconds)
	var now: float = 1.0 - (strike - fighter.move_seconds()) / pace / window

	return fighter.lunge_metres * (1.0 - _covered_at(now))


## The ground velocity with the lunge in it: at least as fast along `forward` as the lunge. A body
## backing away is left alone, and so is one already walking faster.
static func stepped(
	fighter: UnarmedFighter, ground_velocity: Vector3, forward: Vector3, advanced: float
) -> Vector3:
	var flat: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var along: float = ground_velocity.dot(flat)

	if along < -RETREAT_SPEED:
		return ground_velocity

	return ground_velocity + flat * maxf(speed(fighter, advanced) - along, 0.0)


## Part of the way done at this part of the time: a burst that brakes.
static func _covered_at(share: float) -> float:
	var left: float = 1.0 - clampf(share, 0.0, 1.0)

	return 1.0 - left * left
