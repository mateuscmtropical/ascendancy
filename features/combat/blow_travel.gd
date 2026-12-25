class_name BlowTravel
extends RefCounted
## The way the body goes in a blow struck with a direction held. The blow takes the whole body and
## carries it: into the strike as fast as the hero was asked to go, then easing until the next blow
## may start, so a combo advances cut by cut and a run turns into a lunge without a stop. The feet
## step under it by themselves (Footwork). Near an enemy it stops at striking distance; away from
## the locked one it strikes first and hops back. Standing, a blow keeps to its place, but for the
## short step to a locked target (BlowStep). Numbers of Claude, the owner did not choose them.

# gdlint: disable=constant-name
const Kind = BlowFlourish.Kind
# gdlint: enable=constant-name
## The furthest (m) a blow carries the body into its strike, with a common weapon and a heavy one.
const MAX_METERS: float = 1.9
const MAX_HEAVY_METERS: float = 1.5
## A leap covers this much more.
const LEAP_METERS: float = 0.5
## The held blow gathers standing and lunges in its last seconds.
const HEAVY_LUNGE_SECONDS: float = 0.26
## What is left of the speed when the next blow may start.
const GLIDE_SHARE: float = 0.4
## Stepping aside and hopping back (m/s).
const ASIDE_SPEED: float = 4.2
const AWAY_SPEED: float = 5.6
## The hop back starts this long (s) before the strike.
const AWAY_LEAD: float = 0.03
## The body stops with the enemy's middle this far (m), and looks for one this wide of its way.
const STAND_OFF: float = 1.25
const LOOK_AHEAD: float = 5.0
const LOOK_COSINE: float = 0.6
## How fast (m/s2) the body takes the speed of the blow.
const GRIP: float = 90.0
## A direction further than this from the target's (cosine) goes aside; the opposite, away.
const ASIDE_COSINE: float = 0.5

var _way: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _foe: Node3D


## What the direction held asks of a blow at the target in `facing` (zero: nobody locked).
static func kind_toward(asked: Vector3, facing: Vector3) -> Kind:
	var along: float

	if asked.is_zero_approx() or facing.is_zero_approx():
		return Kind.PLAIN

	along = asked.normalized().dot(Vector3(facing.x, 0.0, facing.z).normalized())

	if along <= -ASIDE_COSINE:
		return Kind.AWAY

	return Kind.ASIDE if along < ASIDE_COSINE else Kind.PLAIN


## A blow started: `asked` is the ground velocity the player asks for (zero: standing).
func begin(fighter: UnarmedFighter, asked: Vector3, body: Node3D) -> void:
	_way = asked.normalized() if _carries(fighter) else Vector3.ZERO
	_speed = asked.length()
	_foe = _foe_ahead(body) if not _way.is_zero_approx() and body.is_inside_tree() else null


func is_carrying(fighter: UnarmedFighter) -> bool:
	return fighter.is_attacking() and not _way.is_zero_approx()


## The ground velocity of the body in the blow of now, from `current` (m/s, without Y).
func steer(fighter: UnarmedFighter, current: Vector3, body: Node3D, delta: float) -> Vector3:
	var speed: float = minf(speed_at(fighter), _room_ahead(body) / maxf(delta * 4.0, 0.001))

	return current.move_toward(_way * speed, GRIP * delta)


## How fast the blow carries the body at this instant.
func speed_at(fighter: UnarmedFighter) -> float:
	var pace: float = maxf(fighter.animation_speed_of(fighter.current_move()), 0.01)
	var seconds: float = fighter.move_seconds() / pace
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[fighter.current_move()] / pace
	var chain: float = UnarmedFighter.CHAIN_SECONDS_BY_MOVE[fighter.current_move()] / pace
	var window: float = strike
	var after: float = clampf((seconds - strike) / maxf(chain - strike, 0.01), 0.0, 1.0)
	var metres: float = MAX_HEAVY_METERS if fighter.wields_heavy_weapon() else MAX_METERS

	if fighter.flourish == Kind.AWAY:
		return AWAY_SPEED * (1.0 - after) if seconds >= strike - AWAY_LEAD else 0.0

	if FighterMoves.HEAVY_MOVES.has(fighter.current_move()):
		window = HEAVY_LUNGE_SECONDS

	if seconds < strike - window:
		return 0.0

	if fighter.flourish == Kind.LEAP:
		metres += LEAP_METERS

	var cruise: float = minf(_speed, metres / maxf(window, 0.01))

	if fighter.flourish == Kind.ASIDE:
		cruise = minf(cruise, ASIDE_SPEED)

	return cruise * lerpf(1.0, GLIDE_SHARE, sqrt(after))


## The running blow keeps the run to its strike and the one out of a roll cuts on the spot
## (UnarmedFighter.holds_feet), a kick has its own flight and the plunge falls.
static func _carries(fighter: UnarmedFighter) -> bool:
	var move: UnarmedFighter.Move = fighter.current_move()

	return not (
		fighter.is_plunging()
		or fighter.current_attack() == UnarmedFighter.Attack.KICK
		or FighterMoves.RUNNING_MOVES.has(move)
		or FighterMoves.ROLL_MOVES.has(move)
	)


func _room_ahead(body: Node3D) -> float:
	var away: Vector3

	if not is_instance_valid(_foe) or not _foe.is_inside_tree():
		return INF

	away = _foe.global_position - body.global_position
	away.y = 0.0

	if away.normalized().dot(_way) < LOOK_COSINE:
		return INF

	return maxf(away.length() - STAND_OFF, 0.0)


func _foe_ahead(body: Node3D) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance: float = LOOK_AHEAD

	for foe: Node in body.get_tree().get_nodes_in_group(TargetLock.GROUP):
		var there: Node3D = foe as Node3D
		var away: Vector3

		if there == null:
			continue

		away = there.global_position - body.global_position
		away.y = 0.0

		if away.length() < nearest_distance and away.normalized().dot(_way) >= LOOK_COSINE:
			nearest = there
			nearest_distance = away.length()

	return nearest
