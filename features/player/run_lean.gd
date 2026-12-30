class_name RunLean
extends SkeletonModifier3D
## The trunk alive on the move: it leans into the run with the speed and the push of the start,
## banks into the curves with the (smoothed) turning speed, and stands up again when he stops; the
## hips turn against the shoulders and bob with the stride. The hips lead and the head stays
## nearly level; the feet stay where the clip put them. The tilt used to turn the whole body over
## its feet like a board (CharacterModel.set_sway): now the spine shares it. The rhythm is read
## from the feet of the clip, so any walk or run, its blends and its freezes stay in step.
## Lives before Footwork and the blows of the trunk (HeroMotion). Numbers in MotionTuning.

## What each bone takes of the lean and of the twist; the neck and the head give most of it back.
const LEAN_SHARES: Dictionary[StringName, float] = {
	&"pelvis": 0.45, &"spine_01": 0.3, &"spine_02": 0.25, &"neck_01": -0.35, &"Head": -0.4
}
const TWIST_SHARES: Dictionary[StringName, float] = {
	&"pelvis": -0.6, &"spine_01": 0.6, &"spine_02": 0.4, &"neck_01": -0.4
}
## The arm of the buckler, and the axis (of the body) that takes it up and out.
const SHIELD_ARM: Array[StringName] = [&"upperarm_l"]
const SHIELD_ARM_AXIS: Vector3 = Vector3(-0.7071, 0.7071, 0.0)
const LEGS: Array[Array] = [[&"thigh_l", &"calf_l", &"foot_l"], [&"thigh_r", &"calf_r", &"foot_r"]]
## Going backwards (the enemy locked) the body leans back this much of what it would forwards.
const BACKWARD_SHARE: float = 0.3
## The hips go this far (m) to the side of the lean per radian of it.
const HIP_LEAD: float = 0.25
## and sink this far (m) per radian of the lean into a curve: the weight goes down into the turn.
const CURVE_SINK: float = 0.22
## From one foot to the other (m) at the widest of the clips of the walk and of the run.
const WALK_STRIDE: float = 0.64
const RUN_STRIDE: float = 1.24
## Not told how the body moves for this long (s), the layer lets go (roll, mount, flight).
const LOOSE_SECONDS: float = 0.1
const REST: float = 0.002

const WALK_SPEED: float = PlayerController.SPEED_BY_STANCE[PlayerController.Stance.WALK]
const RUN_SPEED: float = PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN]
const SPRINT_SPEED: float = PlayerController.SPEED_BY_STANCE[PlayerController.Stance.SPRINT]

## Shared: the inspector changes it while the game runs.
@export var tuning: MotionTuning

## Lean of the trunk now (rad): x forward, y to the left of the body.
var lean: Vector2 = Vector2.ZERO
## How fast the body turns (rad/s, positive to its left), smoothed over curve_seconds.
var turn_rate: float = 0.0
## The speed (m/s) the keys ask: letting go of them he stands up while the body still goes on, so
## the head never swings back at the end of the stop.
var asked_speed: float = 0.0
## A buckler hangs from the left hand.
var has_buckler: bool = false

## How much of the layer shows (0-1). Not the engine's influence: it does not reach the bones this
## layer writes twice, and a blow kept the whole lean.
var weight: float = 1.0

var _wanted_lean: Vector2 = Vector2.ZERO
## Twist (rad), rise of the hips (m) and width of the stride (m) for the speed of now.
var _twist: float = 0.0
## How far (rad) the arm of the buckler is up, and is asked to be.
var _arm_lift: float = 0.0
var _wanted_arm_lift: float = 0.0
var _bob: float = 0.0
var _stride: float = WALK_STRIDE
var _last_yaw: float = NAN
var _untold_seconds: float = 0.0
var _lean_bones: PackedInt32Array = PackedInt32Array()
var _twist_bones: PackedInt32Array = PackedInt32Array()
var _leg_bones: Array[PackedInt32Array] = []
var _shield_arm: PackedInt32Array = PackedInt32Array()


func _init(shared_tuning: MotionTuning = null) -> void:
	tuning = shared_tuning
	name = &"RunLean"
	active = false


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton == null:
		return

	_lean_bones = _find_bones(new_skeleton, LEAN_SHARES.keys())
	_twist_bones = _find_bones(new_skeleton, TWIST_SHARES.keys())
	_shield_arm = _find_bones(new_skeleton, SHIELD_ARM)
	_leg_bones.clear()

	for leg in LEGS:
		_leg_bones.append(_find_bones(new_skeleton, leg))


## The body goes at velocity (world), facing the +Z of front, pushed by the tilt of its
## acceleration (BodySway.lean). Each physics step.
func follow(
	velocity: Vector3, front: Basis, push: Vector2, is_grounded: bool, is_acting: bool, delta: float
) -> void:
	var local: Vector3 = front.orthonormalized().inverse() * velocity
	var way: Vector2 = Vector2(local.z, local.x)
	var speed: float = way.length()
	var is_striding: bool = is_grounded and speed > WALK_SPEED * 0.5

	_untold_seconds = 0.0
	_measure_turn(atan2(front.z.x, front.z.z), delta)
	_wanted_lean = _lean_of(way, push)
	_twist = deg_to_rad(_twist_at(speed)) if is_striding else 0.0
	_wanted_arm_lift = 0.0

	if has_buckler and is_striding:
		_wanted_arm_lift = deg_to_rad(
			tuning.shield_arm_lift * clampf(inverse_lerp(RUN_SPEED, SPRINT_SPEED, speed), 0.0, 1.0)
		)

	_bob = tuning.hip_bob * clampf(inverse_lerp(WALK_SPEED, RUN_SPEED, speed), 0.0, 1.0)
	_bob = _bob if is_striding else 0.0
	_stride = remap(
		clampf(speed, WALK_SPEED, RUN_SPEED), WALK_SPEED, RUN_SPEED, WALK_STRIDE, RUN_STRIDE
	)
	_fade(tuning.influence * (tuning.acting_influence if is_acting else 1.0), delta)
	active = active or not _is_resting()


## Forward lean (degrees) at that speed (m/s): upright at a walk, then to the run and the sprint.
func forward_lean_at(speed: float) -> float:
	if speed < RUN_SPEED:
		return tuning.run_lean * clampf(inverse_lerp(WALK_SPEED, RUN_SPEED, speed), 0.0, 1.0)

	return _by_speed(speed, tuning.run_lean, tuning.sprint_lean)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var feet: Array[Transform3D]
	var stride: float
	var shown: Vector2
	var hips: int = _lean_bones[0]

	_untold_seconds += delta

	if _untold_seconds > LOOSE_SECONDS:
		_let_go(delta)

	lean = lean.lerp(_wanted_lean, 1.0 - exp(-delta / tuning.lean_seconds))
	_arm_lift = lerpf(_arm_lift, _wanted_arm_lift, 1.0 - exp(-delta / tuning.lean_seconds))

	if _is_resting():
		lean = Vector2.ZERO
		active = false

		return

	feet = [
		skeleton.get_bone_global_pose(_leg_bones[0][2]),
		skeleton.get_bone_global_pose(_leg_bones[1][2])
	]
	stride = clampf((feet[0].origin.z - feet[1].origin.z) / _stride, -1.0, 1.0)
	shown = lean * weight

	skeleton.set_bone_pose_position(
		hips,
		(
			skeleton.get_bone_pose_position(hips)
			+ (
				BattleBreath.above(skeleton, hips)
				* Vector3(
					shown.y * HIP_LEAD,
					_bob * weight * (2.0 * stride * stride - 1.0) - absf(shown.y) * CURVE_SINK,
					shown.x * HIP_LEAD
				)
			)
		)
	)
	_turn(skeleton, _lean_bones, LEAN_SHARES.values(), Vector3(shown.x, 0.0, -shown.y))
	_turn(skeleton, _shield_arm, [1.0], SHIELD_ARM_AXIS * _arm_lift * weight)
	_turn(skeleton, _twist_bones, TWIST_SHARES.values(), Vector3.UP * _twist * weight * stride)

	for side in 2:
		var leg: PackedInt32Array = _leg_bones[side]

		LegReach.plant_bones(skeleton, leg[0], leg[1], leg[2], feet[side])


func _lean_of(way: Vector2, push: Vector2) -> Vector2:
	var speed: float = way.length()
	var curve_lean: float = _by_speed(speed, tuning.run_curve_lean, tuning.sprint_curve_lean)
	var bank: float = curve_lean * clampf(turn_rate / tuning.full_curve_rate, -1.0, 1.0)
	var most_aside: float = maxf(tuning.sprint_curve_lean, tuning.run_curve_lean)
	var most_ahead: float = tuning.shield_max_lean if has_buckler else tuning.max_lean
	var asked: Vector2 = way.normalized() * forward_lean_at(minf(speed, asked_speed))

	asked.x *= BACKWARD_SHARE if asked.x < 0.0 else 1.0
	asked += Vector2(rad_to_deg(push.x), rad_to_deg(push.y)) * tuning.acceleration_share
	asked.y += bank

	return Vector2(
		deg_to_rad(clampf(asked.x, -tuning.max_lean, most_ahead)),
		deg_to_rad(clampf(asked.y, -most_aside, most_aside))
	)


func _measure_turn(yaw: float, delta: float) -> void:
	var rate: float = 0.0 if is_nan(_last_yaw) else angle_difference(_last_yaw, yaw) / delta

	_last_yaw = yaw
	turn_rate = lerpf(turn_rate, rate, 1.0 - exp(-delta / tuning.curve_seconds))


func _twist_at(speed: float) -> float:
	if speed < RUN_SPEED:
		return remap(speed, WALK_SPEED, RUN_SPEED, tuning.walk_twist, tuning.run_twist)

	return _by_speed(speed, tuning.run_twist, tuning.sprint_twist)


## 0 standing, at_run at the speed of the run, at_sprint at the sprint's and beyond.
static func _by_speed(speed: float, at_run: float, at_sprint: float) -> float:
	if speed <= RUN_SPEED:
		return at_run * speed / RUN_SPEED

	return lerpf(at_run, at_sprint, minf(inverse_lerp(RUN_SPEED, SPRINT_SPEED, speed), 1.0))


func _fade(wanted: float, delta: float) -> void:
	weight = move_toward(weight, wanted, delta / tuning.influence_seconds)


## Nobody moves this body on its feet now: it goes back to the clip.
func _let_go(delta: float) -> void:
	_wanted_lean = Vector2.ZERO
	turn_rate = 0.0
	_twist = 0.0
	_wanted_arm_lift = 0.0
	_bob = 0.0
	_last_yaw = NAN
	_fade(0.0, delta)


func _is_resting() -> bool:
	return _twist == 0.0 and _wanted_lean.length() < REST and lean.length() < REST


static func _turn(
	skeleton: Skeleton3D, bones: PackedInt32Array, shares: Array, turn: Vector3
) -> void:
	var angle: float = turn.length()

	if angle < REST:
		return

	for index in bones.size():
		CastTension.turn_bone_in_body(
			skeleton, bones[index], turn / angle, angle * float(shares[index])
		)


static func _find_bones(skeleton: Skeleton3D, bone_names: Array) -> PackedInt32Array:
	return PackedInt32Array(bone_names.map(skeleton.find_bone))
