class_name EclipseBearing
extends RefCounted
## How who holds the sword of black fire carries himself, over any clip (EclipsePose): straight on
## planted legs, chest out and shoulders back, chin down and the eyes ahead under the brow.
## Gathering the fire he bows over his hands and sinks on his knees. The fists close finger by
## finger.
## Skeleton space: +X left, +Y up, +Z ahead.

const HIPS: StringName = &"pelvis"
const LEGS: Array[Array] = [[&"thigh_l", &"calf_l", &"foot_l"], [&"thigh_r", &"calf_r", &"foot_r"]]
## What each bone leans (rad, + ahead): standing in all his pride, and bowed over his hands.
const PROUD: Dictionary[StringName, float] = {
	&"pelvis": 0.02,
	&"spine_01": -0.02,
	&"spine_02": -0.09,
	&"spine_03": -0.17,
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
## How much more each leans running flat out.
const RUSH: float = 0.24
## The shoulders pulled back (rad).
const SQUARE: float = 0.2
## How stretched the longest leg stands, and how far the hips sink when he bows (m).
const STANDING: float = 0.988
const MAX_RISE: float = 0.14
const SINK: float = 0.11
## Standing, the feet are at least this far from the middle (m), one ahead of the other this much of
## what the clip has, and the toes out this much (rad). The knees go out with them.
const ASTRIDE: float = 0.21
const ALIGNED: float = 0.6
const TOES: float = 0.24
const KNEES: float = 0.3
## How much bigger the ink makes his chest and arms.
const GROWTH: float = 0.09
const CHEST: StringName = &"spine_03"
const NECK: StringName = &"neck_01"
## Of a slow breath, on the chest (rad) and how long it takes (s).
const BREATH: Vector2 = Vector2(0.022, 4.2)
const FINGERS: Array[String] = ["index", "middle", "ring", "pinky"]
## How far each joint of a finger folds in a fist (rad), and what an open hand has of it.
const FOLD: Vector3 = Vector3(1.42, 1.76, 1.12)
const CLAWED: Vector3 = Vector3(-0.12, 0.3, 0.26)
## How far apart the fingers of the open hand go (rad), from the index to the little one.
const SPLAY: Array[float] = [0.16, 0.03, -0.11, -0.26]
## Where each joint of the thumb points in a fist, in the frame of the right hand (X the back of
## it, Y the fingers, Z the thumb side): down and across the fingers.
const THUMB: Array[Vector3] = [
	Vector3(-0.76, 0.62, 0.12), Vector3(-0.42, 0.76, -0.5), Vector3(0.02, 0.24, -0.97)
]

## 0 to 1: how much the ink has made him grow.
var grown: float = 0.0

var _seconds: float = 0.0


## share: how much of his bearing shows over the clip. proud and bowed: 0 to 1. pace: 0 standing,
## 1 walking, 2 running and 3 flat out.
func hold(
	skeleton: Skeleton3D, delta: float, share: float, proud: float, bowed: float, pace: float
) -> void:
	var feet: Array[Transform3D] = []
	var rush: float = clampf(pace - 1.0, 0.0, 2.0) * 0.5 * RUSH

	_seconds += delta

	for leg in LEGS:
		feet.append(skeleton.get_bone_global_pose(skeleton.find_bone(leg[2])))

	for bone in PROUD:
		var lean: float = lerpf(PROUD[bone] * proud, BOWED[bone], bowed)

		if bone.begins_with("spine"):
			lean -= BREATH.x * sin(_seconds * TAU / BREATH.y) * (1.0 - bowed)

		lean += rush * (0.35 if bone in [&"neck_01", &"Head"] else 1.0)
		_toward(skeleton, bone, Basis(Vector3.RIGHT, lean), share)

	for bone: Array in [[CHEST, 1.0 + GROWTH * grown], [NECK, 1.0 / (1.0 + GROWTH * grown)]]:
		skeleton.set_bone_pose_scale(skeleton.find_bone(bone[0]), Vector3.ONE * bone[1])

	for side: Array in [[&"clavicle_l", 1.0], [&"clavicle_r", -1.0]]:
		CastTension.turn_in_body(
			skeleton, side[0], Vector3.UP, side[1] * SQUARE * proud * (1.0 - bowed)
		)

	var still: float = 1.0 - clampf(pace, 0.0, 1.0)

	_spread(feet, still * share)
	_stand(skeleton, feet, still * minf(proud, 1.0), bowed, still * share)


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


## The hips go as high as the legs let them over feet that do not move, or sink.
func _stand(
	skeleton: Skeleton3D, feet: Array[Transform3D], still: float, bowed: float, open: float
) -> void:
	var hips: int = skeleton.find_bone(HIPS)
	var rise: float = MAX_RISE
	var above: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(hips)).basis

	for index in LEGS.size():
		var hip: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(LEGS[index][0])).origin
		var away: Vector3 = hip - feet[index].origin
		var length: float = _leg(skeleton, LEGS[index]) * STANDING
		var flat: float = Vector2(away.x, away.z).length_squared()

		rise = minf(rise, sqrt(maxf(length * length - flat, 0.0)) - away.y)

	skeleton.set_bone_pose_position(
		hips,
		(
			skeleton.get_bone_pose_position(hips)
			+ above.inverse() * Vector3.UP * (rise * still - SINK * bowed)
		)
	)

	for index in LEGS.size():
		var leg: Array[StringName] = []

		leg.assign(LEGS[index])
		LegReach.plant(skeleton, leg, feet[index])

		var thigh: int = skeleton.find_bone(leg[0])
		var hip: Vector3 = skeleton.get_bone_global_pose(thigh).origin

		CastTension.turn_bone_in_body(
			skeleton,
			thigh,
			hip.direction_to(feet[index].origin),
			(2.0 * index - 1.0) * KNEES * open
		)
		LeftArmGrip._set_bone_global_basis(
			skeleton, skeleton.find_bone(leg[2]), feet[index].basis.orthonormalized()
		)


## fist: 0 is a hand open like a claw, 1 is closed as hard as it goes.
static func close_hand(skeleton: Skeleton3D, side: String, fist: float) -> void:
	var hand: Basis
	var mirror: float = 1.0 if side == "r" else -1.0

	for index in FINGERS.size():
		for joint in 3:
			var bone: int = skeleton.find_bone("%s_%02d_%s" % [FINGERS[index], joint + 1, side])

			if bone < 0:
				continue

			var turn: Quaternion = Quaternion(
				Vector3.RIGHT, lerpf(CLAWED[joint], FOLD[joint], fist)
			)

			if joint == 0:
				turn = Quaternion(Vector3.BACK, SPLAY[index] * mirror * (1.0 - fist)) * turn

			skeleton.set_bone_pose_rotation(
				bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * turn
			)

	hand = skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + side)).basis.orthonormalized()

	for joint in THUMB.size():
		var bone: int = skeleton.find_bone("thumb_%02d_%s" % [joint + 1, side])

		if bone < 0:
			continue

		skeleton.set_bone_pose_rotation(
			bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		)

		var points: Vector3 = skeleton.get_bone_global_pose(bone).basis.y.normalized()
		var goal: Vector3 = (hand * (THUMB[joint] * Vector3(mirror, 1.0, 1.0))).normalized()
		var turn: Quaternion = Quaternion(points, goal)

		if turn.get_angle() > 0.001:
			CastTension.turn_bone_in_body(
				skeleton, bone, turn.get_axis().normalized(), turn.get_angle() * fist
			)


## The bone goes that much of the way to how it rests, leaning by lean.
static func _toward(skeleton: Skeleton3D, bone_name: StringName, lean: Basis, share: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var now: Basis = skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	var goal: Basis = lean * skeleton.get_bone_global_rest(bone).basis.orthonormalized()

	LeftArmGrip._set_bone_global_basis(skeleton, bone, now.slerp(goal, share))


static func _leg(skeleton: Skeleton3D, leg: Array) -> float:
	return (
		skeleton.get_bone_rest(skeleton.find_bone(leg[1])).origin.length()
		+ skeleton.get_bone_rest(skeleton.find_bone(leg[2])).origin.length()
	)
