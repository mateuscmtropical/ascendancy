class_name PlungeLegs
extends RefCounted
## The air of the blow out of a jump (LeapChop). He gathers first: he hangs in the air while his
## knees come up and the blade goes behind his head (GATHER_SECONDS, the clip by itself). Then he
## falls on it, faster and faster, curled, and in the last OPEN_SECONDS of the fall the clip runs on
## to UnarmedFighter.PLUNGE_HOLD_SECONDS, the front leg already on the ground under him and the
## blade on its way down. From the landing on the time is the blow's. Numbers of Claude, timed on
## Elden Ring.

## COCKED in tools_src/leap_chop.py.
const TUCK_SECONDS: float = 8.0 / 30.0
const GATHER_SECONDS: float = TUCK_SECONDS
## How long before the ground the legs open and the blade starts.
const OPEN_SECONDS: float = 0.15
## Slower than this (m/s) it is not a fall: he is on the ground, or still going up.
const MIN_FALL_SPEED: float = 0.01
## While he gathers he goes down no faster than this (m/s), and pulled by this much of the gravity.
const HANG_SPEED: float = 0.6
const HANG_GRAVITY: float = 0.55
## Then he falls so (m/s²), to this speed (m/s) at most.
const FALL_PULL: float = 90.0
const FALL_SPEED: float = 14.0
## The clip never goes faster than all of the opening in this long (s).
const LEAST_OPENING: float = 0.1

## How long (s) he has been in the air, and the moment of the clip shown there.
var seconds: float = 0.0
var pose: float = 0.0


## The speed up (m/s) of who is in the blow, from the one he would have falling by himself.
static func fall(fighter: UnarmedFighter, before: float, falling: float, delta: float) -> float:
	if fighter.leap.seconds < GATHER_SECONDS:
		return maxf(lerpf(before, falling, HANG_GRAVITY), minf(before, -HANG_SPEED))

	return maxf(before - FALL_PULL * delta, -FALL_SPEED)


## Holds the clip of the blow of `fighter` at the moment the fall of `body` asks for.
static func hold(
	body: CharacterBody3D, model: CharacterModel, fighter: UnarmedFighter, delta: float
) -> void:
	var wanted: float = pose_seconds(body)

	if fighter.leap.seconds < GATHER_SECONDS:
		fighter.leap.pose = minf(fighter.leap.seconds, TUCK_SECONDS)
	else:
		wanted = UnarmedFighter.PLUNGE_HOLD_SECONDS if body.is_on_floor() else wanted
		fighter.leap.pose = move_toward(
			fighter.leap.pose,
			wanted,
			(UnarmedFighter.PLUNGE_HOLD_SECONDS - TUCK_SECONDS) * delta / LEAST_OPENING
		)

	model.play_animation(fighter.animation_of(fighter.current_move()), 0.0, 0.0, fighter.leap.pose)


## The body is down and the clip is where it lands: the blade may come down.
static func has_landed(body: CharacterBody3D, fighter: UnarmedFighter) -> bool:
	return body.is_on_floor() and fighter.leap.pose >= UnarmedFighter.PLUNGE_HOLD_SECONDS


## The moment of the clip with `seconds_to_ground` to go.
static func pose_seconds_before(seconds_to_ground: float) -> float:
	var weight: float = clampf(seconds_to_ground / OPEN_SECONDS, 0.0, 1.0)

	return lerpf(UnarmedFighter.PLUNGE_HOLD_SECONDS, TUCK_SECONDS, weight)


static func pose_seconds(body: CharacterBody3D) -> float:
	return pose_seconds_before(seconds_to_ground(body))


## Seconds until `body` is on the ground falling as it does in the blow; INF when that is further
## than OPEN_SECONDS, or it does not fall.
static func seconds_to_ground(body: CharacterBody3D) -> float:
	var speed: float = -body.velocity.y
	var reach: float = speed * OPEN_SECONDS + FALL_PULL * OPEN_SECONDS * OPEN_SECONDS * 0.5
	var collision: KinematicCollision3D = KinematicCollision3D.new()

	if speed < MIN_FALL_SPEED:
		return INF

	if not body.test_move(body.global_transform, Vector3.DOWN * reach, collision):
		return INF

	var left: float = collision.get_travel().length()

	return (sqrt(speed * speed + 2.0 * FALL_PULL * left) - speed) / FALL_PULL
