class_name Footwork
extends SkeletonModifier3D
## The hero's feet on the ground while the body travels in a blow, brakes or turns in place. The
## clips are authored standing, so a body that moves under them would slide its feet: here each
## foot stays where it stepped in the world, and steps on its own when the clip's stance has left
## it behind, landing ahead of the body (one foot at a time, both only in a rush). Any clip, weapon
## and grip gets its steps from the same rule, whatever way the body goes. A foot the leg can no
## longer reach comes up on its toes. The legs are the clip's again where the clip walks (release).
## Works on any two-legged skeleton of LEGS and any size (CreatureFeet gives it to the creatures).
## Numbers of Claude, the owner did not choose them.

## A foot came down at point (world), after a step.
signal landed(point: Vector3)

## Thigh, shin, foot and toes of each leg, in the names of the hero's skeleton and in those of
## the goblin's (which has no toes: TOES_SHARE of the leg along the foot).
const LEGS: Array[Array] = [
	[&"thigh_l", &"calf_l", &"foot_l", &"ball_l"],
	[&"thigh_r", &"calf_r", &"foot_r", &"ball_r"],
]
const SMALL_LEGS: Array[Array] = [
	[&"thigh.L", &"shin.L", &"foot.L", &""],
	[&"thigh.R", &"shin.R", &"foot.R", &""],
]
const HIPS: Array[StringName] = [&"pelvis", &"hips"]
const TOES_SHARE: float = 0.18
## The leg (m) every distance here was chosen for; another leg has them in proportion.
const HERO_LEG: float = 0.888
## A foot this far (m) from the clip's stance steps to it; past FAR_ERROR it does not wait for
## the other one to land.
const STEP_ERROR: float = 0.17
const FAR_ERROR: float = 0.8
## A foot turned this far (rad) from the clip's steps too, but not while the body spins on it.
const STEP_TURN: float = 0.7
## Seconds of a step, at rest and with the body at FAST_SPEED (m/s).
const SLOW_STEP_SECONDS: float = 0.24
const FAST_STEP_SECONDS: float = 0.17
const FAST_SPEED: float = 5.0
## The foot lands ahead of the stance by what the body covers in LEAD_SECONDS, no further than
## MAX_LEAD (m), nor than this share of the leg ahead of the hip.
const LANDING_SHARE: float = 0.55
const LEAD_SECONDS: float = 0.09
const MAX_LEAD: float = 0.42
const OVERLAP_SHARE: float = 0.6
const HURRY: float = 2.0
## Slower than this (m/s) no foot is behind.
const STRIDE_SPEED: float = 2.0
## How high the foot goes over the ground: at least, and per metre of the step.
const STEP_LIFT: float = 0.05
const LIFT_PER_METRE: float = 0.09
const REACH_SHARE: float = 0.985
## The hips sink up to this much (m) when a standing foot is out of reach (the raised heel gives
## HEEL_REACH of it), this fast (per second): a long step is a deep one.
const MAX_SINK: float = 0.2
const HEEL_REACH: float = 0.05
const SINK_FOLLOW: float = 30.0
const FADE_SECONDS: float = 0.1
## An asked arrival takes at least this (s); a foot already this near (m) stays.
const MIN_ARRIVAL: float = 0.05
const NEAR_ERROR: float = 0.06
## Gone further than this in one frame (m, and m/s) he was put there: no step goes so far.
const PUT: Vector2 = Vector2(0.6, 30.0)
## How fast (m/s, in the world or on ground) the body goes and whether it spins.
var velocity: Vector3 = Vector3.ZERO
## Moving surface the feet stand on (e.g. a platform or Old Barrow's hull); null for world space.
## A step can disappear between the physics tick and the skeleton update. A freed object
## cannot cross the typed boundary of FootGround.stand_on, even to be checked there.
var ground: Node3D = null:
	get:
		return ground if is_instance_valid(ground) else null
var is_spinning: bool = false
## The feet the clip itself takes off the ground (the creatures' clips; the hero's, HeroFeet says),
## and the ones that go out in a lunge.
var clip_steps: ClipSteps = ClipSteps.new()
var lunge: LungeSteps = LungeSteps.new()
## The hips sink no more than this (m) for a foot out of reach, and are held this much higher.
var deepest: float = MAX_SINK
var ride: float = 0.0
## The feet slide under the body until it stops, where the clip has them (HeroFeet): out of a run or
## of a dodge he brakes in the lunge of the blow, and does not trot to its end.
var skids: bool = false
## Seconds of a step and height of its arc against the hero's.
var haste: float = 1.0
var lift: float = 1.0
## Blows on the move keep the rhythm of a run (the hero's): the foot furthest behind goes first, and
## one out of reach waits until the other is OVERLAP_SHARE into its step, HURRY times as fast.
var strides: bool = false
## He leans over his feet and the ground does not (the hero's): they stay as high as the clip has
## them, or the one ahead went 12 cm under it. A creature leans because the ground does.
var leans_alone: bool = false
## Then the ball of a foot is never lower than this (m, in the world): between two clips the pose is
## a mix of both, and a toe dipped in the ground.
var lowest: float = -INF
## Between two blows on the spot the feet keep their ground (HeroFeet).
var rooted: RootedStance = RootedStance.new()
## Some clips already carry the hips over the front foot (e.g. the bandit's lunge).
## Adding the rear foot's displacement again can make the front leg unable to reach its plant.
var uses_rooted_carry: bool = true
## The hips that walk with these feet.
var stride: StrideTurn
var breath: BattleBreath
var strike: StrikeShape
var hit: HitBend
var points: PointGuard

var _is_held: bool = false
var _weight: float = 0.0
var _planted: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
## The same two, on the surface they stand on.
var _planted_local: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _from_local: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _ground: FootGround = FootGround.new()
## Progress of each foot's step; 1 = on the ground.
var _step: Array[float] = [1.0, 1.0]
var _step_seconds: Array[float] = [SLOW_STEP_SECONDS, SLOW_STEP_SECONDS]
var _legs: Array[Array] = LEGS
var _hips: int = -1
## Thigh, knee, foot and toes of each leg, and the two feet.
var _leg_bones: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _foot_bones: PackedInt32Array = PackedInt32Array([-1, -1])
var _leg_length: float = 0.0
## Seconds the feet have to reach the clip's stance (arrive); 0, nobody asked.
var _arrival: float = 0.0
## Feet on their way to an asked arrival, and feet the clip holds in the air.
var _arriving: Array[bool] = [false, false]
var _is_up: Array[bool] = [false, false]
var _arrives_on_one_foot: bool = false
## This leg against HERO_LEG, in the world and in the skeleton's own measure.
var _size: float = 1.0
var _own_size: float = 1.0
## Up in the skeleton's space (some skeletons lie down inside their model): in the world, and of the
## body itself, which leans.
var _up: Vector3 = Vector3.UP
var _own_up: Vector3 = Vector3.UP
var _sink: float = 0.0
## Where the body was, on the ground it stands on.
var _was_at: Vector3 = Vector3.INF


func _ready() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var leg: Array[StringName] = []

	active = false

	if skeleton == null or not fits(skeleton):
		return

	_legs = LEGS if skeleton.find_bone(LEGS[0][0]) >= 0 else SMALL_LEGS
	_cache_bones(skeleton)
	leg.assign(_legs[0].slice(0, 3))
	_leg_length = LegReach.length(skeleton, leg)
	_own_size = _leg_length / HERO_LEG

	for bone in HIPS:
		_hips = maxi(_hips, skeleton.find_bone(bone))

	_own_up = LegReach.rest_up(skeleton, _hips, _foot_bones[0])


func _cache_bones(skeleton: Skeleton3D) -> void:
	for side in 2:
		_leg_bones[side] = PackedInt32Array(_legs[side].map(skeleton.find_bone))
		_foot_bones[side] = _leg_bones[side][2]


## Has the two legs these steps are for.
static func fits(skeleton: Skeleton3D) -> bool:
	return skeleton.find_bone(LEGS[0][0]) >= 0 or skeleton.find_bone(SMALL_LEGS[0][2]) >= 0


## The feet hold the ground from where they are now.
func hold() -> void:
	if _is_held:
		return

	_is_held = true

	if not active:
		_weight = 0.0
		_measure()
		_take_feet()

	active = true


## Both feet go to the clip's stance now and land together in seconds: the lunge strikes with the
## weight on the front foot. With is_on_one_foot only the one further from it goes and the other
## holds the ground: on the run, both at each cut left the body floating for half of the combo.
func arrive(seconds: float, is_on_one_foot: bool = false) -> void:
	_arrival = maxf(seconds, MIN_ARRIVAL)
	_arrives_on_one_foot = is_on_one_foot


## The legs go back to the clip (it walks, runs or flies).
func release() -> void:
	_is_held = false


## The body was put somewhere else: the feet are where the clip has them there.
func stand_again() -> void:
	_is_held = false
	active = false
	_step = [1.0, 1.0]
	_arriving = [false, false]
	_ground = FootGround.new()


func is_held() -> bool:
	return _is_held


## This leg against the hero's, in the skeleton's own measure.
func own_size() -> float:
	return _own_size


func is_stepping(side: int) -> bool:
	return _step[side] < 1.0


## Where the foot of side (0 left, 1 right) stands in the world.
func planted_at(side: int) -> Vector3:
	return _ground.place() * _planted_local[side].origin


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var to_world: Transform3D = skeleton.global_transform
	var upright: Transform3D = LegReach.upright(to_world, _own_up)
	var leaning: Array[Transform3D] = [_foot(skeleton, 0), _foot(skeleton, 1)]
	var wanted: Array[Transform3D] = leaning.duplicate()
	var is_skewed: bool = LegReach.is_skewed_bones(skeleton, _foot_bones)
	var left_behind: Array[bool]
	var away: Vector3 = Vector3.ZERO
	var moved: Transform3D
	var surface: Transform3D
	var to_surface: Transform3D

	_measure()

	_weight = move_toward(_weight, 1.0 if _is_held and not is_skewed else 0.0, delta / FADE_SECONDS)

	if _weight <= 0.0 and not _is_held:
		active = false
		_step = [1.0, 1.0]
		_arriving = [false, false]
		return

	if _weight <= 0.0 and is_skewed:
		_take_feet()
		return

	moved = _ground.stand_on(ground)
	surface = _ground.place()
	to_surface = surface.affine_inverse()

	for side in 2:
		_planted_local[side] = (moved * _planted_local[side]).orthonormalized()
		_from_local[side] = (moved * _from_local[side]).orthonormalized()

	if _was_put(to_surface * to_world.origin, delta):
		_take_feet()

	for side in 2:
		var was_up: bool = _is_up[side] and clip_steps.is_on

		_planted[side] = (surface * _planted_local[side]).orthonormalized()
		_from[side] = (surface * _from_local[side]).orthonormalized()
		leaning[side] = (to_world * leaning[side]).orthonormalized()
		wanted[side] = (_standing(to_world, upright) * wanted[side]).orthonormalized()

		if leans_alone:
			wanted[side].origin.y = maxf((upright * _foot(skeleton, side)).origin.y, lowest)
			leaning[side].origin.y = maxf(leaning[side].origin.y, lowest)

		_is_up[side] = _is_lifted(skeleton, side)

		# it turns on the ground with the body, and is so turned when that one stops
		if is_spinning:
			_planted[side].basis = wanted[side].basis
			_keep(side)

		if _is_up[side] or skids:
			_planted[side] = clip_steps.go(side, _planted[side], wanted[side], surface, delta)
			_step[side] = 1.0
			_keep(side)

		if was_up and not _is_up[side]:
			landed.emit(_planted[side].origin)

		# In a pass of no time (the blow that lands asks for the pose again) no foot goes anywhere:
		# what the body went until then is still ahead of it.
		if delta > 0.0:
			clip_steps.note(side, to_surface * wanted[side])

	left_behind = [_is_left_behind(skeleton, 0), _is_left_behind(skeleton, 1)]

	if skids:
		_arrival = 0.0
	elif lunge.is_on:
		_lunge(skeleton, wanted)
	else:
		_choose_steps(wanted, left_behind)

	for side in 2:
		var is_alone: bool = left_behind[1 - side] and not is_stepping(1 - side)
		var pace: float = HURRY if strides and is_alone and not lunge.is_on else 1.0

		_move_foot(side, wanted[side], to_world * _hip(skeleton, side), delta, pace)

	for side in 2:
		var apart: Vector3 = _planted[side].origin - wanted[side].origin

		# The hips keep over the feet that stand, not over one that is on its way.
		if not _is_up[side] and apart.length() > away.length():
			away = apart

		wanted[side] = (
			(
				to_world.affine_inverse()
				* leaning[side].interpolate_with(_shown(side, wanted[side]), _weight)
			)
			. orthonormalized()
		)

	rooted.carry_hips(
		skeleton, _hips, away * _weight if uses_rooted_carry else Vector3.ZERO, _own_size, delta
	)
	_sink_hips(skeleton, wanted, delta)

	for side in 2:
		LegReach.stand(
			skeleton,
			_leg_bones[side],
			rooted.flatten(skeleton, _legs[side], wanted[side], _up),
			_toes(skeleton, side),
			_longest(skeleton, side),
			_up
		)


## The body is all at once somewhere else (it came back to life, it changed place): its feet are
## there too, and do not reach for where it was.
func _was_put(at: Vector3, delta: float) -> bool:
	var gone: float = at.distance_to(_was_at)

	_was_at = at

	return is_finite(gone) and gone > maxf(PUT.x, PUT.y * delta)


func _measure() -> void:
	var to_world: Basis = get_skeleton().global_basis

	_size = _own_size * to_world.get_scale().dot(Vector3.ONE) / 3.0
	_up = (to_world.inverse() * Vector3.UP).normalized()


## The body as its feet have it: a clip that steps by itself steps on the ground, that does not lean
## with him. Under the others the feet lean with the body, or their lunges would throw the legs.
func _standing(body: Transform3D, upright: Transform3D) -> Transform3D:
	return upright if clip_steps.is_on else body


## The clip holds that foot off the ground: it is this high over where it rests (ClipSteps).
func _is_lifted(skeleton: Skeleton3D, side: int) -> bool:
	var foot: int = _foot_bones[side]
	var rest: Vector3 = skeleton.get_bone_global_rest(foot) * _toes(skeleton, side)

	return clip_steps.is_up(side, (_foot(skeleton, side).origin - rest).dot(_own_up), _own_size)


## Lowers the hips until the feet on the ground are within reach (feet: where they show, skeleton
## space).
func _sink_hips(skeleton: Skeleton3D, feet: Array[Transform3D], delta: float) -> void:
	var asked: float = 0.0
	var parent: int = skeleton.get_bone_parent(_hips)
	var above: Basis = skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis()

	for side in 2:
		var leg: Vector3 = _hip(skeleton, side) - feet[side] * -_toes(skeleton, side)
		var reach: float = _longest(skeleton, side) + HEEL_REACH * _own_size
		var away: float = leg.slide(_up).length()
		var highest: float = sqrt(maxf(reach * reach - away * away, 0.0))

		if not is_stepping(side):
			asked = maxf(asked, leg.dot(_up) - highest)

	asked = minf(asked, deepest * _own_size) - ride * _own_size
	_sink = lerpf(_sink, asked * _weight, 1.0 - exp(-SINK_FOLLOW * delta))
	skeleton.set_bone_pose_position(
		_hips, skeleton.get_bone_pose_position(_hips) - above.inverse() * (_up * _sink)
	)


func _take_feet() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var body: Transform3D = skeleton.global_transform
	var standing: Transform3D = _standing(body, LegReach.upright(body, _own_up))

	_ground.stand_on(ground)

	for side in 2:
		_planted[side] = (standing * _foot(skeleton, side)).orthonormalized()
		_from[side] = _planted[side]
		_keep(side)
		_from_local[side] = _planted_local[side]
		_step[side] = 1.0
		# one already in the air goes on with the clip from here, not from where it last saw it
		clip_steps.note(side, _planted_local[side])


## The place of that foot now is kept on the surface it stands on.
func _keep(side: int) -> void:
	_planted_local[side] = (_ground.place().affine_inverse() * _planted[side]).orthonormalized()


## The foot's turn at the root of its toes: the point that stands (the heel rolls over it).
func _foot(skeleton: Skeleton3D, side: int) -> Transform3D:
	var foot: Transform3D = skeleton.get_bone_global_pose(_foot_bones[side])

	return Transform3D(foot.basis, foot.orthonormalized() * _toes(skeleton, side))


func _hip(skeleton: Skeleton3D, side: int) -> Vector3:
	return skeleton.get_bone_global_pose(_leg_bones[side][0]).origin


## From the ankle, in the foot's turn; a clip may swell the bones (the slime's).
func _toes(skeleton: Skeleton3D, side: int) -> Vector3:
	var foot: int = _foot_bones[side]
	var toes: int = _leg_bones[side][3]
	var swell: float = skeleton.get_bone_global_pose(foot).basis.get_scale().y

	if toes < 0:
		return Vector3.UP * TOES_SHARE * _leg_length * swell

	return skeleton.get_bone_pose_position(toes) * swell


## How far from the hip the ankle may go: nearly the straight leg, or as far as the clip has it.
func _longest(skeleton: Skeleton3D, side: int) -> float:
	var ankle: Vector3 = skeleton.get_bone_global_pose(_foot_bones[side]).origin

	return maxf(
		_length(skeleton, side) * REACH_SHARE, _hip(skeleton, side).distance_to(ankle) + 0.001
	)


## The straight leg as long as the clip shows it now.
func _length(skeleton: Skeleton3D, side: int) -> float:
	var knee: Vector3 = skeleton.get_bone_global_pose(_leg_bones[side][1]).origin
	var ankle: Vector3 = skeleton.get_bone_global_pose(_foot_bones[side]).origin

	return _hip(skeleton, side).distance_to(knee) + knee.distance_to(ankle)


## The foot left furthest behind steps first; the other waits for it to land.
func _choose_steps(wanted: Array[Transform3D], left_behind: Array[bool]) -> void:
	var errors: Array[float] = [_error(0, wanted[0]), _error(1, wanted[1])]
	var first: int = 0 if errors[0] >= errors[1] else 1

	if strides and velocity.length() > STRIDE_SPEED:
		first = 0 if (_planted[1].origin - _planted[0].origin).dot(velocity) >= 0.0 else 1

	if _arrival > 0.0:
		for side in 2:
			if _arrives_on_one_foot and side != _goer(first) and not is_stepping(side):
				continue

			if (
				is_stepping(side)
				or errors[side] + velocity.length() * _arrival > NEAR_ERROR * _size
			):
				_lift_foot(side, _arrival)
				_arriving[side] = true

		_arrival = 0.0

	for side: int in [first, 1 - first]:
		var may_leave: bool = left_behind[side] and not rooted.is_striking
		var is_out: bool = may_leave and errors[side] > NEAR_ERROR * _size
		var is_due: bool = (
			errors[side] > rooted.patience(_planted, wanted[side], side, _ahead()) * _size
			or is_out
			or (not rooted.is_striking and _is_turned(side, wanted[side]))
		)
		var is_other_away: bool = strides and _step[1 - side] < OVERLAP_SHARE
		var is_forced: bool = is_out and not is_other_away or errors[side] > FAR_ERROR * _size
		var is_free: bool = is_forced or not is_stepping(1 - side)

		# The one that stands while the other arrives leaves only out of reach.
		if _arriving[1 - side] and not (_arrives_on_one_foot and is_forced):
			continue

		if is_due and is_free and not is_stepping(side):
			_lift_foot(
				side,
				(
					haste
					* lerpf(
						SLOW_STEP_SECONDS,
						FAST_STEP_SECONDS,
						minf(velocity.length() / FAST_SPEED, 1.0)
					)
				)
			)


## A foot at a time goes to where the strike needs it; one that stays drags when it is out of reach.
func _lunge(skeleton: Skeleton3D, wanted: Array[Transform3D]) -> void:
	var front: int = 0 if (wanted[0].origin - wanted[1].origin).dot(_ahead()) > 0.0 else 1

	_arrival = 0.0

	for side in 2:
		var away: float = _error(side, wanted[side].translated(lunge.ahead))
		var seconds: float = lunge.step_of(side, side == front, away)
		var hip: Vector3 = skeleton.global_transform * _hip(skeleton, side)
		var reach: float = (_length(skeleton, side) / _own_size * REACH_SHARE + HEEL_REACH) * _size

		if seconds > 0.0 and not (is_stepping(0) or is_stepping(1) or _is_up[1 - side]):
			_lift_foot(side, seconds)
		elif not is_stepping(side) and not _is_up[side]:
			_planted[side].origin = LegReach.dragged(
				_planted[side].origin, hip + Vector3.DOWN * deepest * _size, reach
			)
			_keep(side)


func _ahead() -> Vector3:
	return get_skeleton().global_basis.z.normalized()


## Who goes on one foot: the one already in the air, or the one whose turn it is.
func _goer(first: int) -> int:
	return first if is_stepping(first) or not is_stepping(1 - first) else 1 - first


func _lift_foot(side: int, seconds: float) -> void:
	_from[side] = _planted[side]
	_from_local[side] = _planted_local[side]
	_step[side] = 0.0
	_step_seconds[side] = seconds


## The toes further from the hip than the leg is long have left the ground: that foot steps at once.
func _is_left_behind(skeleton: Skeleton3D, side: int) -> bool:
	var hip: Vector3 = skeleton.global_transform * _hip(skeleton, side)
	var away: Vector3 = hip - _planted[side].origin

	return away.length() > _length(skeleton, side) * _size / _own_size and away.dot(velocity) >= 0.0


func _error(side: int, wanted: Transform3D) -> float:
	var away: Vector3 = wanted.origin - _planted[side].origin

	return Vector2(away.x, away.z).length()


func _is_turned(side: int, wanted: Transform3D) -> bool:
	var turn: float = absf(angle_difference(LegReach.yaw(_planted[side]), LegReach.yaw(wanted)))

	return not is_spinning and turn > STEP_TURN


func _move_foot(side: int, wanted: Transform3D, hip: Vector3, delta: float, pace: float) -> void:
	var landing: Transform3D = wanted.orthonormalized()
	var lead: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var before: float = _step[side]
	var left: float
	var ahead: float
	var room: float

	if not is_stepping(side):
		return

	_step[side] = minf(before + delta * pace / _step_seconds[side], 1.0)
	left = (1.0 - _step[side]) * _step_seconds[side]
	ahead = (wanted.origin - hip).dot(lead.normalized())
	room = clampf(HERO_LEG * _size * LANDING_SHARE - ahead, 0.0, MAX_LEAD * _size)
	landing.origin += lunge.ahead if lunge.is_on else lead * left

	if not lunge.is_on and (not _arriving[side] or _arrives_on_one_foot):
		landing.origin += (lead * LEAD_SECONDS).limit_length(room)

	if clip_steps.is_on:
		_go_on(side, landing, before, clip_steps.fastest * delta)
	else:
		_planted[side] = _from[side].interpolate_with(landing, smoothstep(0.0, 1.0, _step[side]))

	_keep(side)

	if not is_stepping(side):
		_arriving[side] = false
		landed.emit(_planted[side].origin)


## The step goes on from where the foot is, no further than most (m), later if it has to: a landing
## that changes under it, as the clip moves it, does not throw the foot.
func _go_on(side: int, landing: Transform3D, before: float, most: float) -> void:
	var share: float = _share_of_what_is_left(before, _step[side])
	var way: float = _planted[side].origin.distance_to(landing.origin) * share

	if way > most:
		_step[side] = lerpf(before, _step[side], most / way)
		share = _share_of_what_is_left(before, _step[side])

	_planted[side] = _planted[side].interpolate_with(landing, share)


## The part of the way still ahead that a step goes between these two moments of it (0-1).
static func _share_of_what_is_left(before: float, now: float) -> float:
	var done: float = smoothstep(0.0, 1.0, before)

	if now >= 1.0:
		return 1.0

	return (smoothstep(0.0, 1.0, now) - done) / maxf(1.0 - done, 0.0001)


## Where the foot shows: on its place, at the height the clip gives it (a step up or down under
## the body goes with it) plus the arc of its step. On its place it turns with the body it carries
## only when that one spins.
func _shown(side: int, wanted: Transform3D) -> Transform3D:
	var shown: Transform3D = _planted[side]
	var way: Vector3 = shown.origin - _from[side].origin
	var arc: float = (
		sin(PI * _step[side]) * lift * (STEP_LIFT * _size + LIFT_PER_METRE * way.length())
	)
	var turn: float = (
		0.0 if is_spinning else angle_difference(LegReach.yaw(wanted), LegReach.yaw(shown))
	)

	if rooted.is_on and way.dot(shown.origin - _planted[1 - side].origin) < 0.0:
		arc *= RootedStance.LOW_ARC

	shown.basis = Basis(Vector3.UP, turn) * wanted.basis.orthonormalized()
	shown.origin.y = wanted.origin.y + (arc if is_stepping(side) else 0.0)

	return shown
