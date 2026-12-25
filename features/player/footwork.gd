class_name Footwork
extends SkeletonModifier3D
## The hero's feet on the ground while the body travels in a blow, brakes or turns in place. The
## clips are authored standing, so a body that moves under them would slide its feet: here each
## foot stays where it stepped in the world, and steps on its own when the clip's stance has left
## it behind, landing ahead of the body (one foot at a time, both only in a rush). Any clip, weapon
## and grip gets its steps from the same rule, whatever way the body goes. A foot the leg can no
## longer reach comes up on its toes. The legs are the clip's again where the clip walks (release).
## Numbers of Claude, the owner did not choose them.

## A foot came down at point (world), after a step.
signal landed(point: Vector3)

const LEGS: Array[Array] = [
	[&"thigh_l", &"calf_l", &"foot_l", &"ball_l"],
	[&"thigh_r", &"calf_r", &"foot_r", &"ball_r"],
]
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
## The foot lands ahead of the stance by what the body covers in this long, no further than
## MAX_LEAD (m).
## A step lands no further than this share of the leg ahead of the hip.
const LANDING_SHARE: float = 0.76
const LEAD_SECONDS: float = 0.09
const MAX_LEAD: float = 0.42
## How high the foot goes over the ground: at least, and per metre of the step.
const STEP_LIFT: float = 0.05
const LIFT_PER_METRE: float = 0.09
## Highest the ankle turns up over the toes (rad) when the leg is short.
const MAX_HEEL: float = 1.0
const HEEL_TRIES: int = 8
const REACH_SHARE: float = 0.985
## The hips sink up to this much (m) when a standing foot is out of reach (the raised heel gives
## HEEL_REACH of it), this fast (per second): a long step is a deep one.
const MAX_SINK: float = 0.2
const HEEL_REACH: float = 0.05
const SINK_FOLLOW: float = 30.0
const FADE_SECONDS: float = 0.1
## How fast (m/s, in the world) the body goes and whether it spins.
var velocity: Vector3 = Vector3.ZERO
var is_spinning: bool = false
## The hips that walk with these feet.
var stride: StrideTurn

var _is_held: bool = false
var _weight: float = 0.0
var _planted: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
## Progress of each foot's step; 1 = on the ground.
var _step: Array[float] = [1.0, 1.0]
var _step_seconds: Array[float] = [SLOW_STEP_SECONDS, SLOW_STEP_SECONDS]
var _leg_length: float = 0.0
var _sink: float = 0.0


func _ready() -> void:
	active = false


## The feet hold the ground from where they are now.
func hold() -> void:
	if _is_held:
		return

	_is_held = true

	if not active:
		_weight = 0.0
		_take_feet()

	active = true


## The legs go back to the clip (it walks, runs or flies).
func release() -> void:
	_is_held = false


func is_held() -> bool:
	return _is_held


func is_stepping(side: int) -> bool:
	return _step[side] < 1.0


## Where the foot of side (0 left, 1 right) stands in the world.
func planted_at(side: int) -> Vector3:
	return _planted[side].origin


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var to_world: Transform3D = skeleton.global_transform
	var wanted: Array[Transform3D] = [_foot(skeleton, 0), _foot(skeleton, 1)]

	if _leg_length == 0.0:
		_leg_length = LegReach.length(skeleton, _leg(0))

	_weight = move_toward(_weight, 1.0 if _is_held else 0.0, delta / FADE_SECONDS)

	if _weight <= 0.0 and not _is_held:
		active = false

		return

	for side in 2:
		wanted[side] = to_world * wanted[side]

	_choose_steps(wanted, [_is_left_behind(skeleton, 0), _is_left_behind(skeleton, 1)])

	for side in 2:
		_move_foot(side, wanted[side], to_world * _hip(skeleton, side), delta)

	for side in 2:
		wanted[side] = (
			to_world.affine_inverse()
			* wanted[side].interpolate_with(_shown(side, wanted[side]), _weight)
		)

	_sink_hips(skeleton, wanted, delta)

	for side in 2:
		_reach(skeleton, side, wanted[side])


## Lowers the hips until the feet on the ground are within reach (feet: where they show, skeleton
## space).
func _sink_hips(skeleton: Skeleton3D, feet: Array[Transform3D], delta: float) -> void:
	var deepest: float = 0.0
	var reach: float = _leg_length * REACH_SHARE + HEEL_REACH
	var pelvis: int = skeleton.find_bone(&"pelvis")
	var above: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(pelvis)).basis

	for side in 2:
		var hip: Vector3 = _hip(skeleton, side)
		var ankle: Vector3 = feet[side] * -_toes(skeleton, side)
		var away: float = Vector2(hip.x - ankle.x, hip.z - ankle.z).length()
		var highest: float = sqrt(maxf(reach * reach - away * away, 0.0))

		if not is_stepping(side):
			deepest = maxf(deepest, hip.y - ankle.y - highest)

	_sink = lerpf(_sink, minf(deepest, MAX_SINK) * _weight, 1.0 - exp(-SINK_FOLLOW * delta))
	skeleton.set_bone_pose_position(
		pelvis, skeleton.get_bone_pose_position(pelvis) + above.inverse() * (Vector3.DOWN * _sink)
	)


func _take_feet() -> void:
	var skeleton: Skeleton3D = get_skeleton()

	for side in 2:
		_planted[side] = (skeleton.global_transform * _foot(skeleton, side)).orthonormalized()
		_step[side] = 1.0


func _leg(side: int) -> Array[StringName]:
	var bones: Array[StringName] = []

	bones.assign(LEGS[side].slice(0, 3))

	return bones


## The foot's turn at the root of its toes: the point that stands (the heel rolls over it).
func _foot(skeleton: Skeleton3D, side: int) -> Transform3D:
	var foot: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(LEGS[side][2]))

	return Transform3D(foot.basis, foot * _toes(skeleton, side))


func _hip(skeleton: Skeleton3D, side: int) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(LEGS[side][0])).origin


func _toes(skeleton: Skeleton3D, side: int) -> Vector3:
	return skeleton.get_bone_pose_position(skeleton.find_bone(LEGS[side][3]))


## The foot left furthest behind steps first; the other waits for it to land.
func _choose_steps(wanted: Array[Transform3D], left_behind: Array[bool]) -> void:
	var errors: Array[float] = [_error(0, wanted[0]), _error(1, wanted[1])]
	var first: int = 0 if errors[0] >= errors[1] else 1

	for side: int in [first, 1 - first]:
		var is_due: bool = (
			errors[side] > STEP_ERROR or left_behind[side] or _is_turned(side, wanted[side])
		)
		var is_forced: bool = left_behind[side] or errors[side] > FAR_ERROR
		var is_free: bool = is_forced or not is_stepping(1 - side)

		if is_due and is_free and not is_stepping(side):
			_from[side] = _planted[side]
			_step[side] = 0.0
			_step_seconds[side] = lerpf(
				SLOW_STEP_SECONDS, FAST_STEP_SECONDS, minf(velocity.length() / FAST_SPEED, 1.0)
			)


## The toes further from the hip than the leg is long have left the ground: that foot steps at once.
func _is_left_behind(skeleton: Skeleton3D, side: int) -> bool:
	var hip: Vector3 = skeleton.global_transform * _hip(skeleton, side)
	var away: Vector3 = hip - _planted[side].origin

	return away.length() > _leg_length and away.dot(velocity) >= 0.0


func _error(side: int, wanted: Transform3D) -> float:
	var away: Vector3 = wanted.origin - _planted[side].origin

	return Vector2(away.x, away.z).length()


func _is_turned(side: int, wanted: Transform3D) -> bool:
	var turn: float = absf(angle_difference(_yaw(_planted[side]), _yaw(wanted)))

	return not is_spinning and turn > STEP_TURN


## The bearing of a foot: its toes point along the bone's +Y.
static func _yaw(foot: Transform3D) -> float:
	return atan2(foot.basis.y.x, foot.basis.y.z)


func _move_foot(side: int, wanted: Transform3D, hip: Vector3, delta: float) -> void:
	var landing: Transform3D = wanted.orthonormalized()
	var lead: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var left: float
	var ahead: float
	var room: float

	if not is_stepping(side):
		return

	_step[side] = minf(_step[side] + delta / _step_seconds[side], 1.0)
	left = (1.0 - _step[side]) * _step_seconds[side]
	ahead = (wanted.origin - hip).dot(lead.normalized())
	room = clampf(_leg_length * LANDING_SHARE - ahead, 0.0, MAX_LEAD)
	landing.origin += lead * left + (lead * LEAD_SECONDS).limit_length(room)
	_planted[side] = _from[side].interpolate_with(landing, smoothstep(0.0, 1.0, _step[side]))

	if not is_stepping(side):
		landed.emit(_planted[side].origin)


## Where the foot shows: on its place, at the height the clip gives it (a step up or down under
## the body goes with it) plus the arc of its step. On its place it turns with the body it carries
## only when that one spins.
func _shown(side: int, wanted: Transform3D) -> Transform3D:
	var shown: Transform3D = _planted[side]
	var way: Vector3 = shown.origin - _from[side].origin
	var arc: float = sin(PI * _step[side]) * (STEP_LIFT + LIFT_PER_METRE * way.length())
	var turn: float = 0.0 if is_spinning else angle_difference(_yaw(wanted), _yaw(shown))

	shown.basis = Basis(Vector3.UP, turn) * wanted.basis.orthonormalized()
	shown.origin.y = wanted.origin.y + (arc if is_stepping(side) else 0.0)

	return shown


## Bends the leg so the toes stand at target (skeleton space); short of it,
## the heel comes up over the toes.
func _reach(skeleton: Skeleton3D, side: int, target: Transform3D) -> void:
	var hip: Vector3 = _hip(skeleton, side)
	var toes: Vector3 = target.origin
	var ankle: Vector3 = target * -_toes(skeleton, side)
	var axis: Vector3 = Vector3.UP.cross(Vector3(toes.x - ankle.x, 0.0, toes.z - ankle.z))
	var raised: Transform3D = Transform3D(target.basis, ankle)
	var angle: float = 0.0

	axis = axis.normalized()

	for attempt in HEEL_TRIES:
		var reach: float = hip.distance_to(raised.origin)

		if reach <= _leg_length * REACH_SHARE or axis.is_zero_approx():
			break

		angle = MAX_HEEL * (attempt + 1) / HEEL_TRIES
		raised.basis = Basis(axis, angle) * target.basis
		raised.origin = toes + Basis(axis, angle) * (ankle - toes)

	LegReach.plant(skeleton, _leg(side), raised)

	if angle > 0.0:
		CastTension.turn_in_body(skeleton, LEGS[side][3], axis, -angle)
