class_name EclipseFists
extends RefCounted
## The fingers of who holds the sword of black fire: closed hard on it, or open like a claw while it
## is born between his hands (EclipsePose).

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
