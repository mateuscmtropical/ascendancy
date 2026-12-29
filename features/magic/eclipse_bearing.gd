class_name EclipseBearing
extends RefCounted
## The body of who holds the sword of black fire, over any clip (EclipsePose): the trunk, the head
## and the legs. At rest he stands straight on planted legs, chest out and shoulders back, chin down
## and the eyes ahead under the brow. Gathering the fire he bows over his hands. In a blow hips,
## trunk and feet go where the moment says (EclipseBlows): a foot that carries him stays where it
## stands in the world and the other steps. Skeleton space: +X left, +Y up, +Z ahead.

const HIPS: StringName = &"pelvis"
const LEGS: Array[Array] = [[&"thigh_l", &"calf_l", &"foot_l"], [&"thigh_r", &"calf_r", &"foot_r"]]
## What each bone leans (rad, + ahead): standing in all his pride, and bowed over his hands.
const PROUD: Dictionary[StringName, float] = {
	&"pelvis": 0.02,
	&"spine_01": -0.02,
	&"spine_02": -0.12,
	&"spine_03": -0.22,
	&"neck_01": 0.12,
	&"Head": 0.25,
}
const BOWED: Dictionary[StringName, float] = {
	&"pelvis": 0.16,
	&"spine_01": 0.24,
	&"spine_02": 0.32,
	&"spine_03": 0.38,
	&"neck_01": 0.52,
	&"Head": 0.62,
}
## The share of the lean and of the twist of a blow that has gone in up to each bone.
const SHARE: Dictionary[StringName, float] = {
	&"pelvis": 0.3, &"spine_01": 0.55, &"spine_02": 0.8, &"spine_03": 1.0
}
## The head looks at who he strikes: how far it turns on the shoulders (rad), how fast (1/s) and how
## much of the lean stays in it.
const LOOKS: float = 1.25
const LOOK_FOLLOW: float = 16.0
const HEAD_LEAN: float = 0.3
## How much more each leans running flat out.
const RUSH: float = 0.24
## The shoulders pulled back (rad).
const SQUARE: float = 0.32
## How stretched the longest leg stands, and how far the hips sink when he bows (m).
const STANDING: float = 0.988
const MAX_RISE: float = 0.14
const SINK: float = 0.11
## Standing, the feet are at least this far from the middle (m), one ahead of the other this much of
## what the clip has, and the toes out this much (rad).
const ASTRIDE: float = 0.26
const ALIGNED: float = 1.0
const TOES: float = 0.24
## How much bigger the ink makes his chest and arms.
const GROWTH: float = 0.12
const CHEST: StringName = &"spine_03"
const NECK: StringName = &"neck_01"
## The bone of the hips against the middle of the two hips, and from the ankle to the ball (m).
const HIP_JOINTS: Vector3 = Vector3(0.0, -0.015, -0.051)
const BALL: Vector3 = Vector3(0.0, -0.089, 0.149)
## How high a foot goes in a step (m), and how far its heel can come up (rad).
const LIFT: float = 0.09
const MAX_HEEL: float = 1.15
## How much the toes hang in a leap (rad for each metre off the ground).
const HANGING: float = 1.9
## Of a slow breath, on the chest (rad) and how long it takes (s).
const BREATH: Vector2 = Vector2(0.022, 4.2)

## 0 to 1: how much the ink has made him grow; chest out; bowed over his hands; and how much the
## feet and the hips are those of the blow.
var grown: float = 0.0
var proud: float = 1.0
var bowed: float = 0.0
var rooted: float = 0.0
## 0 standing, 1 walking, 2 running and 3 flat out.
var pace: float = 0.0

var _seconds: float = 0.0
var _looks: float = 0.0
## Where the ankles are over the ground he stands on (m), as the clip has them.
var _sole: float = 0.1
## Where each foot stands in the world, and where it left from.
var _stands: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _left_from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _clip_feet: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _shown: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]


## share: how much of his bearing shows over the clip.
func hold(skeleton: Skeleton3D, delta: float, share: float, now: EclipseBlows.Moment) -> void:
	var feet: Array[Transform3D] = []
	var still: float = 1.0 - clampf(pace, 0.0, 1.0)
	var chest: float = now.yaw + now.twist
	var ahead: float = clampf(wrapf(-chest, -PI, PI), -LOOKS, LOOKS)

	_seconds += delta
	_looks = lerpf(_looks, ahead, 1.0 - exp(-LOOK_FOLLOW * delta))

	for leg in LEGS:
		feet.append(skeleton.get_bone_global_pose(skeleton.find_bone(leg[2])))

	if rooted <= 0.0 and still > 0.9:
		_sole = lerpf(_sole, minf(feet[0].origin.y, feet[1].origin.y), 1.0 - exp(-8.0 * delta))

	_spread(feet, still * share)
	_clip_feet = feet.duplicate()

	for index in feet.size():
		feet[index] = _between(
			feet[index], skeleton.global_transform.affine_inverse() * _stands[index], rooted
		)

	_bend(skeleton, now, share)
	_grow(skeleton)
	_put_hips(skeleton, feet, now, still)

	for index in feet.size():
		_plant(skeleton, index, feet[index], now.yaw * rooted, maxf(still * share, rooted))
		_shown[index] = skeleton.global_transform * feet[index]

	# With the legs of the clip a foot stands wherever it is seen.
	if rooted <= 0.0:
		_stands = _shown.duplicate()
		_left_from = _shown.duplicate()


## A new moment of the blow: a foot that steps leaves from where it stands.
func set_off() -> void:
	_left_from = _stands.duplicate()


## The feet share of the way to where the moment has them.
func step_to(skeleton: Skeleton3D, next: EclipseBlows.Moment, share: float) -> void:
	for index in 2:
		var spot: Vector4 = next.feet[index]

		if spot.w <= 0.0:
			continue

		var goal: Transform3D = (
			skeleton.global_transform
			* Transform3D(
				Basis(Vector3.UP, spot.z) * _flat(skeleton, index),
				Vector3(spot.x, _sole + next.leap, spot.y)
			)
		)

		_stands[index] = _between(_left_from[index], goal, smoothstep(0.0, 1.0, share))
		_stands[index].origin += Vector3.UP * LIFT * sin(PI * clampf(share, 0.0, 1.0))


## The moment is there: who stepped stands.
func arrive(skeleton: Skeleton3D, there: EclipseBlows.Moment) -> void:
	if skeleton != null and rooted > 0.0:
		step_to(skeleton, there, 1.0)

	set_off()


## Back under him as the clip stands, the one behind first.
func step_back(skeleton: Skeleton3D, share: float) -> void:
	var home: Transform3D = skeleton.global_transform.affine_inverse()
	var behind: int = int((home * _left_from[1]).origin.z < (home * _left_from[0]).origin.z)

	for index in 2:
		var part: float = clampf(share * 2.0 - float(index != behind), 0.0, 1.0)
		var goal: Transform3D = skeleton.global_transform * _clip_feet[index]

		_stands[index] = _between(_left_from[index], goal, smoothstep(0.0, 1.0, part))
		_stands[index].origin += Vector3.UP * LIFT * 0.6 * sin(PI * part)


## Trunk and head.
func _bend(skeleton: Skeleton3D, now: EclipseBlows.Moment, share: float) -> void:
	var rush: float = clampf(pace - 1.0, 0.0, 2.0) * 0.5 * RUSH

	for bone in PROUD:
		var is_head: bool = not SHARE.has(bone)
		var lean: float = lerpf(PROUD[bone] * proud, BOWED[bone], bowed)
		var part: float = 1.0 if is_head else SHARE[bone]
		var turn: Basis = Basis(Vector3.UP, now.yaw + now.twist * inverse_lerp(0.3, 1.0, part))

		if bone.begins_with("spine"):
			lean -= BREATH.x * sin(_seconds * TAU / BREATH.y) * (1.0 - bowed) * proud

		lean += rush * (0.35 if is_head else 1.0)

		if is_head:
			turn *= Basis(Vector3.UP, _looks * (0.45 if bone == NECK else 1.0))
			part = HEAD_LEAN

		turn *= Basis(Vector3.BACK, -now.side * part) * Basis(Vector3.RIGHT, lean + now.lean * part)
		_toward(skeleton, bone, turn, share)

	for side: Array in [[&"clavicle_l", 1.0], [&"clavicle_r", -1.0]]:
		CastTension.turn_in_body(
			skeleton, side[0], Vector3.UP, side[1] * SQUARE * proud * (1.0 - bowed)
		)


func _grow(skeleton: Skeleton3D) -> void:
	for bone: Array in [[CHEST, 1.0 + GROWTH * grown], [NECK, 1.0 / (1.0 + GROWTH * grown)]]:
		skeleton.set_bone_pose_scale(skeleton.find_bone(bone[0]), Vector3.ONE * bone[1])


## The feet of who stands his ground.
func _spread(feet: Array[Transform3D], share: float) -> void:
	var middle: float = (feet[0].origin.z + feet[1].origin.z) * 0.5

	for index in feet.size():
		var side: float = 1.0 - 2.0 * index
		var foot: Transform3D = feet[index]

		foot.origin.x = lerpf(foot.origin.x, side * maxf(side * foot.origin.x, ASTRIDE), share)
		foot.origin.z = lerpf(foot.origin.z, lerpf(middle, foot.origin.z, ALIGNED), share)
		foot.basis = Basis(Vector3.UP, side * TOES * share) * foot.basis
		feet[index] = foot


## At rest the hips go as high as the legs let them over feet that do not move, or sink; in a blow
## they are where the moment says.
func _put_hips(
	skeleton: Skeleton3D, feet: Array[Transform3D], now: EclipseBlows.Moment, still: float
) -> void:
	var hips: int = skeleton.find_bone(HIPS)
	var above: Transform3D = skeleton.get_bone_global_pose(skeleton.get_bone_parent(hips))
	var place: Vector3 = skeleton.get_bone_global_pose(hips).origin
	var length: float = _leg(skeleton, 0) * STANDING
	var rise: float = MAX_RISE
	var goal: Vector3

	for index in LEGS.size():
		var hip: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(LEGS[index][0])).origin
		var away: Vector3 = hip - feet[index].origin
		var flat: float = Vector2(away.x, away.z).length_squared()

		rise = minf(rise, sqrt(maxf(length * length - flat, 0.0)) - away.y)

	place.y += rise * still * minf(proud, 1.0) * (1.0 - rooted) - SINK * bowed
	goal = Vector3(0.0, _sole + length, 0.0) + now.hips + Basis(Vector3.UP, now.yaw) * HIP_JOINTS
	skeleton.set_bone_pose_position(hips, above.affine_inverse() * place.lerp(goal, rooted))


## Thigh and shin to where the foot stands, the knee over the toes. Too far away, the heel comes up.
func _plant(skeleton: Skeleton3D, index: int, foot: Transform3D, yaw: float, share: float) -> void:
	var thigh: int = skeleton.find_bone(LEGS[index][0])
	var calf: int = skeleton.find_bone(LEGS[index][1])
	var ankle: int = skeleton.find_bone(LEGS[index][2])
	var first: float = skeleton.get_bone_rest(calf).origin.length()
	var second: float = skeleton.get_bone_rest(ankle).origin.length()
	var hip: Vector3 = skeleton.get_bone_global_pose(thigh).origin
	var turned: Basis = foot.basis.orthonormalized() * _flat(skeleton, index).inverse()
	var toes: Vector3 = (turned * Vector3.BACK).slide(Vector3.UP).normalized()
	var clip_knee: Vector3 = skeleton.get_bone_global_pose(calf).origin - hip
	var heel: float = 0.0
	var at: Vector3 = foot.origin

	while hip.distance_to(at) > (first + second) * 0.995 and heel < MAX_HEEL:
		var ball: Vector3 = foot.origin + turned * BALL

		heel += 0.06
		at = ball - Basis(toes.cross(Vector3.DOWN), heel) * (turned * BALL)

	heel = maxf(heel, minf((foot.origin.y - _sole) * HANGING * rooted, MAX_HEEL))

	var way: Vector3 = hip.direction_to(at)
	var knee: Vector3 = clip_knee.slide(way).normalized().slerp(
		(toes + Basis(Vector3.UP, yaw) * Vector3.BACK * 0.6).slide(way).normalized(), share
	)
	var joints: PackedVector3Array = LeftArmGrip.solve_two_bone(hip, at, first, second, knee)

	LeftArmGrip._set_bone_global_basis(
		skeleton, thigh, LeftArmGrip.frame_from(knee.cross(way), hip.direction_to(joints[0]))
	)
	LeftArmGrip._set_bone_global_basis(
		skeleton, calf, LeftArmGrip.frame_from(knee.cross(way), joints[0].direction_to(joints[1]))
	)
	LeftArmGrip._set_bone_global_basis(
		skeleton, ankle, Basis(toes.cross(Vector3.DOWN), heel) * foot.basis.orthonormalized()
	)


## The bone goes that much of the way to how it rests, turned by turn.
static func _toward(skeleton: Skeleton3D, bone_name: StringName, turn: Basis, share: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var now: Basis = skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	var goal: Basis = turn * skeleton.get_bone_global_rest(bone).basis.orthonormalized()

	LeftArmGrip._set_bone_global_basis(skeleton, bone, now.slerp(goal, share))


static func _between(from: Transform3D, to: Transform3D, share: float) -> Transform3D:
	return Transform3D(
		from.basis.orthonormalized().slerp(to.basis.orthonormalized(), share),
		from.origin.lerp(to.origin, share)
	)


## How a foot flat on the ground is turned.
static func _flat(skeleton: Skeleton3D, index: int) -> Basis:
	return skeleton.get_bone_global_rest(skeleton.find_bone(LEGS[index][2])).basis.orthonormalized()


static func _leg(skeleton: Skeleton3D, index: int) -> float:
	return (
		skeleton.get_bone_rest(skeleton.find_bone(LEGS[index][1])).origin.length()
		+ skeleton.get_bone_rest(skeleton.find_bone(LEGS[index][2])).origin.length()
	)
