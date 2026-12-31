class_name LegReach
extends RefCounted
## IK de dois ossos da perna, no espaço do esqueleto: BodyAccents segura os pés com o quadril que
## desce e Footwork os prende no mundo com o corpo que avança.

const SKEW: float = 1.1
## Highest the ankle turns up over the toes (rad) when the leg is short.
const MAX_HEEL: float = 1.0
const HEEL_TRIES: int = 8


## O joelho dobra (ou estica) até a distância do quadril ao pé ser a de target, a coxa gira até o
## pé chegar lá e o pé volta à rotação de target. leg: coxa, canela e pé.
static func plant(skeleton: Skeleton3D, leg: Array[StringName], target: Transform3D) -> void:
	plant_bones(
		skeleton,
		skeleton.find_bone(leg[0]),
		skeleton.find_bone(leg[1]),
		skeleton.find_bone(leg[2]),
		target
	)


static func plant_bones(
	skeleton: Skeleton3D, thigh: int, calf: int, foot: int, target: Transform3D
) -> void:
	var hip: Vector3 = skeleton.get_bone_global_pose(thigh).origin
	var knee: Vector3 = skeleton.get_bone_global_pose(calf).origin
	var ankle: Vector3 = skeleton.get_bone_global_pose(foot).origin
	var thigh_length: float = hip.distance_to(knee)
	var shin_length: float = knee.distance_to(ankle)
	var reach: float = clampf(
		hip.distance_to(target.origin),
		absf(thigh_length - shin_length) + 0.001,
		thigh_length + shin_length - 0.001
	)
	var bend: float = (
		_knee_angle(thigh_length, shin_length, hip.distance_to(ankle))
		- _knee_angle(thigh_length, shin_length, reach)
	)
	var hinge: Vector3 = (knee - hip).cross(ankle - knee)
	var swing: Quaternion
	var calf_turn: Quaternion

	# Perna esticada não tem plano: o joelho dobra para a frente.
	hinge = hinge.normalized() if hinge.length_squared() > 1e-8 else Vector3.RIGHT
	CastTension.turn_bone_in_body(skeleton, calf, hinge, bend)
	ankle = skeleton.get_bone_global_pose(foot).origin
	swing = Quaternion((ankle - hip).normalized(), (target.origin - hip).normalized())

	if swing.get_angle() > 1e-5:
		CastTension.turn_bone_in_body(
			skeleton, thigh, swing.get_axis().normalized(), swing.get_angle()
		)

	calf_turn = skeleton.get_bone_global_pose(calf).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(
		foot, calf_turn.inverse() * target.basis.get_rotation_quaternion()
	)


## Bends the leg (thigh, knee, foot and toes, -1 without toes) so the toes stand at target (in the
## skeleton's space, up there too); where the ankle would be further than longest from the hip, the
## heel comes up over them. toes: from the ankle, in the foot's turn.
static func stand(
	skeleton: Skeleton3D,
	leg: PackedInt32Array,
	target: Transform3D,
	toes: Vector3,
	longest: float,
	up: Vector3
) -> void:
	var hip: Vector3 = skeleton.get_bone_global_pose(leg[0]).origin
	var ankle: Vector3 = target * -toes
	var axis: Vector3 = up.cross((target.origin - ankle).slide(up)).normalized()
	var raised: Transform3D = Transform3D(target.basis, ankle)
	var angle: float = 0.0

	for attempt in HEEL_TRIES:
		if hip.distance_to(raised.origin) <= longest or axis.is_zero_approx():
			break

		angle = MAX_HEEL * (attempt + 1) / HEEL_TRIES
		raised.basis = Basis(axis, angle) * target.basis
		raised.origin = target.origin + Basis(axis, angle) * (ankle - target.origin)

	plant_bones(skeleton, leg[0], leg[1], leg[2], raised)

	if angle > 0.0 and leg[3] >= 0:
		CastTension.turn_bone_in_body(skeleton, leg[3], axis, -angle)


## Comprimento da perna esticada, do quadril ao tornozelo.
static func length(skeleton: Skeleton3D, leg: Array[StringName]) -> float:
	return (
		skeleton.get_bone_rest(skeleton.find_bone(leg[1])).origin.length()
		+ skeleton.get_bone_rest(skeleton.find_bone(leg[2])).origin.length()
	)


## The bearing of a foot: its toes point along the bone's +Y.
static func yaw(foot: Transform3D) -> float:
	return atan2(foot.basis.y.x, foot.basis.y.z)


## Which way is up in the skeleton's own space: from the foot to the hips as they rest (some
## skeletons lie down inside their model).
static func rest_up(skeleton: Skeleton3D, hips: int, foot: int) -> Vector3:
	var rise: Vector3 = (
		skeleton.get_bone_global_rest(hips).origin - skeleton.get_bone_global_rest(foot).origin
	)
	var axis: int = rise.abs().max_axis_index()
	var up: Vector3 = Vector3.ZERO

	up[axis] = signf(rise[axis])

	return up


## The body standing straight over the same spot, however it leans: the ground under its feet does
## not lean with it. up is its own (rest_up).
static func upright(body: Transform3D, up: Vector3) -> Transform3D:
	var leaning: Vector3 = (body.basis * up).normalized()

	return Transform3D(Basis(Quaternion(leaning, Vector3.UP)) * body.basis, body.origin)


## Where toes that stay on the ground go when the hip leaves them further than reach (all in the
## world): along it, as near as the leg takes them.
static func dragged(toes: Vector3, hip: Vector3, reach: float) -> Vector3:
	var under: Vector3 = Vector3(hip.x, toes.y, hip.z)
	var height: float = hip.y - toes.y
	var most: float = sqrt(maxf(reach * reach - height * height, 0.0))

	return under + (toes - under).limit_length(most)


## Ângulo de dentro do joelho com o quadril a reach do pé (lei dos cossenos).
static func _knee_angle(thigh_length: float, shin_length: float, reach: float) -> float:
	var cosine: float = (
		(thigh_length * thigh_length + shin_length * shin_length - reach * reach)
		/ (2.0 * thigh_length * shin_length)
	)

	return acos(clampf(cosine, -1.0, 1.0))


## A clip that stretches the body (the slime's) this much more one way than another has the feet:
## the leg cannot be bent true in a skewed skeleton.
static func is_skewed(skeleton: Skeleton3D, feet: Array) -> bool:
	for foot: StringName in feet:
		var bone: int = skeleton.find_bone(foot)
		var stretch: Vector3 = skeleton.get_bone_global_pose(bone).basis.get_scale()

		if stretch[stretch.max_axis_index()] > stretch[stretch.min_axis_index()] * SKEW:
			return true

	return false


static func is_skewed_bones(skeleton: Skeleton3D, feet: PackedInt32Array) -> bool:
	for bone in feet:
		var stretch: Vector3 = skeleton.get_bone_global_pose(bone).basis.get_scale()

		if stretch[stretch.max_axis_index()] > stretch[stretch.min_axis_index()] * SKEW:
			return true

	return false
