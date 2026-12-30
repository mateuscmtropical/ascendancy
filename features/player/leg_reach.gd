class_name LegReach
extends RefCounted
## IK de dois ossos da perna, no espaço do esqueleto: BodyAccents segura os pés com o quadril que
## desce e Footwork os prende no mundo com o corpo que avança.

const SKEW: float = 1.1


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
		CastTension.turn_bone_in_body(skeleton, thigh, swing.get_axis().normalized(), swing.get_angle())

	calf_turn = skeleton.get_bone_global_pose(calf).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(
		foot, calf_turn.inverse() * target.basis.get_rotation_quaternion()
	)


## Comprimento da perna esticada, do quadril ao tornozelo.
static func length(skeleton: Skeleton3D, leg: Array[StringName]) -> float:
	return (
		skeleton.get_bone_rest(skeleton.find_bone(leg[1])).origin.length()
		+ skeleton.get_bone_rest(skeleton.find_bone(leg[2])).origin.length()
	)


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
