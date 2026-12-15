class_name LeftArmGrip
extends SkeletonModifier3D
## Põe o braço esquerdo no marcador grip_off da arma na mão direita no mesmo quadro (sem atraso),
## com a palma alinhada ao cabo e o cotovelo acompanhando o giro do tronco.
## Substitui o TwoBoneIK3D no esqueleto para armas cuja segunda pegada não cai onde os clipes
## melee/*_2H põem a mão esquerda.

const MAIN_BONE: StringName = WeaponHands.MAIN_BONE
const CHEST_BONE: StringName = &"spine_03"
const CLAVICLE_BONE: StringName = &"clavicle_l"
const ARM_BONES: Array[StringName] = [&"upperarm_l", &"lowerarm_l", &"hand_l"]
## Para onde o cotovelo esquerdo aponta no espaço do peito em descanso (+X esquerda, +Y cima,
## +Z frente), equivalente a ELBOWS_DOWN["elbow_l"] em tools_src/sword_holds.py.
const CHEST_ELBOW_POLE: Vector3 = Vector3(0.9, -0.6, -0.2)
## Protação extra da clavícula quando o pulso alvo passa do alcance do braço (número do Neon,
## dono não escolheu; abaixo dos 30 graus de sword_rig.PROTRACT_DEGREES).
const MAX_CLAVICLE_PROTRACT_RAD: float = deg_to_rad(25.0)
const SOLVE_ROUNDS: int = 6
const MIN_BEND_MARGIN: float = 0.001
const EPSILON: float = 1e-6

var weapon: Node3D
## Posição de grip_off no espaço local de `weapon`.
var off_grip_local: Vector3 = Vector3.ZERO

var _main_index: int = -1
var _chest_index: int = -1
var _clavicle_index: int = -1
var _upper_index: int = -1
var _lower_index: int = -1
var _hand_index: int = -1
var _upper_length: float = 0.0
var _lower_length: float = 0.0
var _chest_rest_inverse: Basis = Basis.IDENTITY


func _init() -> void:
	name = &"LeftArmGrip"


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton == null:
		_upper_index = -1

		return

	_bind_skeleton(new_skeleton)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var main_pose: Transform3D
	var weapon_pose: Transform3D
	var grip_point: Vector3
	var blade_axis: Vector3
	var elbow_pole: Vector3
	var shoulder: Vector3
	var fallback_side: Vector3
	var forearm: Vector3
	var elbow: Vector3
	var wrist: Vector3
	var hand_basis: Basis
	var upper_dir: Vector3
	var hinge: Vector3

	if skeleton == null or not is_instance_valid(weapon):
		return

	if _upper_index < 0:
		_bind_skeleton(skeleton)

	if _upper_index < 0:
		return

	main_pose = skeleton.get_bone_global_pose(_main_index)
	weapon_pose = main_pose * weapon.transform
	grip_point = weapon_pose * off_grip_local
	blade_axis = _safe_direction(weapon_pose.basis * Vector3.UP, Vector3.UP)
	elbow_pole = chest_elbow_pole(skeleton)
	shoulder = skeleton.get_bone_global_pose(_upper_index).origin
	fallback_side = _safe_direction(main_pose.basis * Vector3.UP, Vector3.RIGHT)
	forearm = _safe_direction(grip_point - shoulder, Vector3.FORWARD)
	hand_basis = grip_hand_basis(blade_axis, forearm, fallback_side)
	shoulder = _protract_clavicle_if_needed(
		skeleton, shoulder, grip_point - hand_basis * WeaponHands.OFF_GRIP_OFFSET
	)
	elbow = shoulder
	wrist = grip_point

	for _round in SOLVE_ROUNDS:
		var target_wrist: Vector3
		var bend: PackedVector3Array

		hand_basis = grip_hand_basis(blade_axis, forearm, fallback_side)
		target_wrist = grip_point - hand_basis * WeaponHands.OFF_GRIP_OFFSET
		bend = solve_two_bone(shoulder, target_wrist, _upper_length, _lower_length, elbow_pole)
		elbow = bend[0]
		wrist = bend[1]
		forearm = _safe_direction(wrist - elbow, forearm)

	hand_basis = grip_hand_basis(blade_axis, forearm, fallback_side)
	upper_dir = _safe_direction(elbow - shoulder, forearm)
	hinge = _safe_direction(
		(elbow - (shoulder + wrist) * 0.5).cross(wrist - shoulder), elbow_pole.cross(upper_dir)
	)
	_set_bone_global_basis(skeleton, _upper_index, frame_from(hinge, upper_dir))
	_set_bone_global_basis(skeleton, _lower_index, frame_from(hinge, forearm))
	_set_bone_global_basis(skeleton, _hand_index, hand_basis)


## Direção do polo do cotovelo esquerdo acompanhando o giro atual do peito (spine_03).
func chest_elbow_pole(skeleton: Skeleton3D) -> Vector3:
	var chest_basis: Basis = skeleton.get_bone_global_pose(_chest_index).basis.orthonormalized()
	var chest_turn: Basis = chest_basis * _chest_rest_inverse

	return _safe_direction(chest_turn * CHEST_ELBOW_POLE, Vector3.RIGHT)


## Base da mão fechada no cabo: +Z acompanha a direção da arma (blade), +Y acompanha o antebraço
## perpendicular ao cabo e +X fecha a base direita (equivalente a sword_rig.sword_hand).
static func grip_hand_basis(
	blade: Vector3, forearm: Vector3, fallback_side: Vector3 = Vector3.RIGHT
) -> Basis:
	var along_blade: Vector3 = _safe_direction(blade, Vector3.UP)
	var across: Vector3 = forearm - along_blade * forearm.dot(along_blade)
	var fallback_across: Vector3 = fallback_side - along_blade * fallback_side.dot(along_blade)
	var side: Vector3

	if across.length_squared() > EPSILON:
		side = across.normalized()
	elif fallback_across.length_squared() > EPSILON:
		side = fallback_across.normalized()
	else:
		side = _orthogonal_to(along_blade)

	return Basis(side.cross(along_blade), side, along_blade)


## Base ortonormal com +Y ao longo de `y_axis` e +X o mais perto possível de `x_axis`
## (equivalente a sword_rig.frame_from).
static func frame_from(x_axis: Vector3, y_axis: Vector3) -> Basis:
	var along: Vector3 = _safe_direction(y_axis, Vector3.UP)
	var side_raw: Vector3 = x_axis - along * x_axis.dot(along)
	var side: Vector3 = _safe_direction(side_raw, _orthogonal_to(along))

	return Basis(side, along, side.cross(along))


## Junta do meio (cotovelo) e ponta alcançada (pulso) de um membro de dois ossos, dobrando na
## direção de `pole` (equivalente a build_combat_animations.bend_point).
static func solve_two_bone(
	root: Vector3, end: Vector3, first: float, second: float, pole: Vector3
) -> PackedVector3Array:
	var reach: Vector3 = end - root
	var min_distance: float = absf(first - second) + MIN_BEND_MARGIN
	var max_distance: float = first + second - MIN_BEND_MARGIN
	var distance: float = clampf(reach.length(), min_distance, max_distance)
	var axis: Vector3 = _safe_direction(reach, Vector3.FORWARD)
	var along: float = (first * first - second * second + distance * distance) / (2.0 * distance)
	var out_raw: Vector3 = pole - axis * pole.dot(axis)
	var out: Vector3 = _safe_direction(out_raw, _orthogonal_to(axis))
	var lift: float = sqrt(maxf(first * first - along * along, 0.0))

	return PackedVector3Array([root + axis * along + out * lift, root + axis * distance])


func _bind_skeleton(skeleton: Skeleton3D) -> void:
	var upper_rest: Vector3
	var lower_rest: Vector3
	var hand_rest: Vector3
	var chest_rest: Basis

	_main_index = skeleton.find_bone(MAIN_BONE)
	_chest_index = skeleton.find_bone(CHEST_BONE)
	_clavicle_index = skeleton.find_bone(CLAVICLE_BONE)
	_upper_index = skeleton.find_bone(ARM_BONES[0])
	_lower_index = skeleton.find_bone(ARM_BONES[1])
	_hand_index = skeleton.find_bone(ARM_BONES[2])

	if _upper_index < 0 or _lower_index < 0 or _hand_index < 0:
		_upper_index = -1

		return

	upper_rest = skeleton.get_bone_global_rest(_upper_index).origin
	lower_rest = skeleton.get_bone_global_rest(_lower_index).origin
	hand_rest = skeleton.get_bone_global_rest(_hand_index).origin
	chest_rest = skeleton.get_bone_global_rest(_chest_index).basis.orthonormalized()
	_upper_length = upper_rest.distance_to(lower_rest)
	_lower_length = lower_rest.distance_to(hand_rest)
	_chest_rest_inverse = chest_rest.inverse()


## Se o alvo do pulso fica além do comprimento do braço, gira a clavícula esquerda na direção dele
## só o suficiente para alcançá-lo (até MAX_CLAVICLE_PROTRACT_RAD).
func _protract_clavicle_if_needed(
	skeleton: Skeleton3D, shoulder: Vector3, target_wrist: Vector3
) -> Vector3:
	var max_reach: float = _upper_length + _lower_length - MIN_BEND_MARGIN
	var missing: float = shoulder.distance_to(target_wrist) - max_reach
	var clavicle_origin: Vector3
	var to_shoulder: Vector3
	var to_target: Vector3
	var axis_raw: Vector3
	var turn_angle: float

	if missing <= 0.0 or _clavicle_index < 0:
		return shoulder

	clavicle_origin = skeleton.get_bone_global_pose(_clavicle_index).origin
	to_shoulder = shoulder - clavicle_origin
	to_target = target_wrist - clavicle_origin
	axis_raw = to_shoulder.cross(to_target)

	if to_shoulder.length_squared() <= EPSILON or axis_raw.length_squared() <= EPSILON:
		return shoulder

	turn_angle = minf(
		missing / to_shoulder.length(),
		minf(to_shoulder.angle_to(to_target), MAX_CLAVICLE_PROTRACT_RAD)
	)
	CastTension.turn_in_body(skeleton, CLAVICLE_BONE, axis_raw.normalized(), turn_angle)

	return skeleton.get_bone_global_pose(_upper_index).origin


static func _set_bone_global_basis(skeleton: Skeleton3D, bone: int, desired_basis: Basis) -> void:
	var parent: int = skeleton.get_bone_parent(bone)
	var parent_basis: Basis = (
		skeleton.get_bone_global_pose(parent).basis.orthonormalized()
		if parent >= 0
		else Basis.IDENTITY
	)
	var local_basis: Basis = (parent_basis.inverse() * desired_basis).orthonormalized()

	skeleton.set_bone_pose_rotation(bone, local_basis.get_rotation_quaternion())


static func _safe_direction(vector: Vector3, fallback: Vector3) -> Vector3:
	return vector.normalized() if vector.length_squared() > EPSILON else fallback.normalized()


static func _orthogonal_to(axis: Vector3) -> Vector3:
	var reference: Vector3 = Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP

	return reference.cross(axis).normalized()
