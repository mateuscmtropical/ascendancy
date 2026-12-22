class_name BodyAccents
extends SkeletonModifier3D
## Trejeitos por cima das animações, somados às juntas do clipe: os ociosos que o IdleGestures
## sorteia com o corpo parado no descanso (olhar em volta com a cabeça na frente e o tronco atrás,
## trocar o peso de perna, rolar os ombros, espreguiçar), a cabeça que vira antes do corpo na
## curva (head_lead) e o joelho que dobra no pouso e volta (knee_dip). Quadril que desce ou
## escorrega deixa os pés onde estavam (IK de dois ossos: o joelho dobra o que falta e a perna
## gira até o pé). Filho do Skeleton3D, depois do UpperBodyOverlay e antes do CastTension; sem
## nada a fazer fica inativo.

## Olhar em volta: para um lado, segura, para o outro, volta. Tronco vem atrasado.
const LOOK_YAW_KEYS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.16, 1.0),
	Vector2(0.42, 1.0),
	Vector2(0.6, -0.8),
	Vector2(0.82, -0.8),
	Vector2(1.0, 0.0),
]
## Negativo = rosto para cima.
const LOOK_PITCH_KEYS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.16, -0.5),
	Vector2(0.42, -0.2),
	Vector2(0.6, 0.6),
	Vector2(0.82, 0.3),
	Vector2(1.0, 0.0),
]
const LOOK_TORSO_LAG: float = 0.05
## Giro (rad) de cada osso no olhar cheio; somados, a cabeça vira ~45°.
const LOOK_HEAD_YAW: float = 0.42
const LOOK_NECK_YAW: float = 0.2
const LOOK_CHEST_YAW: float = 0.16
const LOOK_HEAD_PITCH: float = 0.16
## Entra, segura e sai (trocar o peso, espreguiçar).
const HOLD_KEYS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.25, 1.0),
	Vector2(0.75, 1.0),
	Vector2(1.0, 0.0),
]
## Trocar o peso: o quadril escorrega para cima da perna de apoio (fração do comprimento da
## perna), sobe desse lado, os ombros pendem para o outro e o pé solto ergue o calcanhar.
const SHIFT_SHARE: float = 0.04
const SHIFT_HIP_ROLL: float = 0.07
const SHIFT_SHOULDER_COUNTER: float = 1.7
## Pé solto: sobe e vai à frente (fração da perna) e a ponta desce (rad).
const SHIFT_HEEL_LIFT: Vector3 = Vector3(0.0, 0.02, 0.03)
const SHIFT_TOES_DOWN: float = 0.14
## Rolar os ombros duas vezes: sobem, vão para trás e descem (a ida para trás vem um quarto
## de volta depois da subida).
const ROLL_RISE_KEYS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.18, 1.0),
	Vector2(0.38, 0.1),
	Vector2(0.58, 1.0),
	Vector2(0.8, 0.1),
	Vector2(1.0, 0.0),
]
const ROLL_BACK_KEYS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.1, -0.5),
	Vector2(0.28, 1.0),
	Vector2(0.44, -0.4),
	Vector2(0.66, 1.0),
	Vector2(0.84, 0.0),
	Vector2(1.0, 0.0),
]
const ROLL_RISE: float = 0.17
const ROLL_BACK: float = 0.15
const ROLL_HEAD_TILT: float = 0.08
## Espreguiçar: peito abre para cima, ombros e braços para trás, rosto para o céu.
const STRETCH_CHEST_ARCH: float = 0.09
const STRETCH_HEAD_UP: float = 0.24
const STRETCH_SHOULDERS_BACK: float = 0.18
const STRETCH_ARMS_BACK: float = 0.38
const STRETCH_ARMS_OUT: float = 0.16
## Pouso: knee_dip 1 desce o quadril esta fração da perna; o tronco dobra um pouco junto.
const DIP_SHARE: float = 0.07
const DIP_CHEST_FOLD: float = 0.6
const DIP_HEAD_COUNTER: float = 0.3
## Curva: quanto do head_lead fica no pescoço (o resto vai na cabeça).
const LEAD_NECK_SHARE: float = 0.35
const REST: float = 0.001
const LEFT_LEG: Array[StringName] = [&"thigh_l", &"calf_l", &"foot_l"]
const RIGHT_LEG: Array[StringName] = [&"thigh_r", &"calf_r", &"foot_r"]

var gestures: IdleGestures = IdleGestures.new(0, 4.0, Vector2(4.0, 8.0))
## Corpo parado no descanso: os ociosos podem tocar.
var is_still: bool = false:
	set(value):
		is_still = value
		active = active or value
## Cabeça na frente da curva (rad, positivo = para a esquerda do corpo).
var head_lead: float = 0.0:
	set(value):
		head_lead = value
		active = active or absf(value) > REST
## Braço esquerdo afastado do corpo (rad): passa por fora da bainha (SheathSwing.arm_out).
var left_arm_out: float = 0.0:
	set(value):
		left_arm_out = value
		active = active or value > REST
## The right one, past the scabbard of the left hand's weapon.
var right_arm_out: float = 0.0:
	set(value):
		right_arm_out = value
		active = active or value > REST
## Joelho dobrado no pouso, de 0 a ~1.
var knee_dip: float = 0.0:
	set(value):
		knee_dip = maxf(value, 0.0)
		active = active or knee_dip > REST

## Metade da perna (coxa ou canela, no espaço do esqueleto); medida no primeiro uso.
var _leg_segment: float = 0.0
## Onde cada pé estava antes de o quadril mexer (espaço do esqueleto).
var _left_foot: Transform3D
var _right_foot: Transform3D
var _gesture_poses: Dictionary[IdleGestures.Gesture, Callable] = {
	IdleGestures.Gesture.LOOK_AROUND: _pose_look_around,
	IdleGestures.Gesture.SHIFT_WEIGHT: _pose_shift_weight,
	IdleGestures.Gesture.ROLL_SHOULDERS: _pose_roll_shoulders,
	IdleGestures.Gesture.STRETCH: _pose_stretch,
}


func _ready() -> void:
	active = false


func is_at_rest() -> bool:
	return (
		gestures.is_resting()
		and knee_dip <= REST
		and absf(head_lead) <= REST
		and left_arm_out <= REST
		and right_arm_out <= REST
	)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var pose: Callable
	var moves_hips: bool

	if _leg_segment == 0.0:
		_leg_segment = _measure_leg_segment(skeleton)

	gestures.advance(delta, is_still)
	pose = _gesture_poses.get(gestures.gesture, Callable())
	moves_hips = knee_dip > REST or gestures.gesture == IdleGestures.Gesture.SHIFT_WEIGHT

	if moves_hips:
		_left_foot = skeleton.get_bone_global_pose(skeleton.find_bone(LEFT_LEG[2]))
		_right_foot = skeleton.get_bone_global_pose(skeleton.find_bone(RIGHT_LEG[2]))

	if pose.is_valid():
		pose.call(skeleton, gestures.progress, gestures.weight * gestures.vigor, gestures.side)

	if absf(head_lead) > REST:
		_pose_head_lead(skeleton)

	if left_arm_out > REST:
		CastTension.turn_in_body(skeleton, &"upperarm_l", Vector3.BACK, left_arm_out)

	if right_arm_out > REST:
		CastTension.turn_in_body(skeleton, &"upperarm_r", Vector3.FORWARD, right_arm_out)

	if knee_dip > REST:
		_pose_knee_dip(skeleton)

	if moves_hips:
		_plant_foot(skeleton, LEFT_LEG, _left_foot)
		_plant_foot(skeleton, RIGHT_LEG, _right_foot)

	if not is_still and is_at_rest():
		active = false


func _pose_look_around(skeleton: Skeleton3D, t: float, amount: float, side: float) -> void:
	var yaw: float = IdleGestures.curve_value(LOOK_YAW_KEYS, t) * side * amount
	var torso_yaw: float = (
		IdleGestures.curve_value(LOOK_YAW_KEYS, maxf(t - LOOK_TORSO_LAG, 0.0)) * side * amount
	)
	var pitch: float = IdleGestures.curve_value(LOOK_PITCH_KEYS, t) * amount

	CastTension.turn_in_body(skeleton, &"spine_03", Vector3.UP, torso_yaw * LOOK_CHEST_YAW)
	CastTension.turn_in_body(skeleton, &"neck_01", Vector3.UP, yaw * LOOK_NECK_YAW)
	CastTension.turn_in_body(skeleton, &"Head", Vector3.UP, yaw * LOOK_HEAD_YAW)
	CastTension.turn_in_body(skeleton, &"Head", Vector3.RIGHT, pitch * LOOK_HEAD_PITCH)


## side 1 = peso na perna esquerda (o corpo olha para +Z, a esquerda dele é +X).
func _pose_shift_weight(skeleton: Skeleton3D, t: float, amount: float, side: float) -> void:
	var hold: float = IdleGestures.curve_value(HOLD_KEYS, t) * amount
	var shift: float = side * hold * SHIFT_SHARE * 2.0 * _leg_segment
	var roll: float = side * hold * SHIFT_HIP_ROLL

	_move_in_body(skeleton, &"pelvis", Vector3(shift, 0.0, 0.0))
	CastTension.turn_in_body(skeleton, &"pelvis", Vector3.BACK, roll)
	CastTension.turn_in_body(skeleton, &"spine_01", Vector3.BACK, -roll * SHIFT_SHOULDER_COUNTER)
	CastTension.turn_in_body(skeleton, &"Head", Vector3.BACK, roll * SHIFT_SHOULDER_COUNTER * 0.5)

	if side > 0.0:
		_right_foot = _lift_heel(_right_foot, hold)
	else:
		_left_foot = _lift_heel(_left_foot, hold)


func _pose_roll_shoulders(skeleton: Skeleton3D, t: float, amount: float, side: float) -> void:
	var rise: float = IdleGestures.curve_value(ROLL_RISE_KEYS, t) * amount * ROLL_RISE
	var back: float = IdleGestures.curve_value(ROLL_BACK_KEYS, t) * amount * ROLL_BACK
	var tilt: float = IdleGestures.curve_value(HOLD_KEYS, t) * amount * side * ROLL_HEAD_TILT

	CastTension.turn_in_body(skeleton, &"spine_03", Vector3.RIGHT, -back * 0.3)
	CastTension.turn_in_body(skeleton, &"clavicle_l", Vector3.BACK, rise)
	CastTension.turn_in_body(skeleton, &"clavicle_r", Vector3.BACK, -rise)
	CastTension.turn_in_body(skeleton, &"clavicle_l", Vector3.UP, back)
	CastTension.turn_in_body(skeleton, &"clavicle_r", Vector3.UP, -back)
	CastTension.turn_in_body(skeleton, &"Head", Vector3.BACK, tilt)


func _pose_stretch(skeleton: Skeleton3D, t: float, amount: float, _side: float) -> void:
	var hold: float = IdleGestures.curve_value(HOLD_KEYS, t) * amount

	CastTension.turn_in_body(skeleton, &"spine_02", Vector3.RIGHT, -hold * STRETCH_CHEST_ARCH)
	CastTension.turn_in_body(skeleton, &"spine_03", Vector3.RIGHT, -hold * STRETCH_CHEST_ARCH)
	CastTension.turn_in_body(skeleton, &"Head", Vector3.RIGHT, -hold * STRETCH_HEAD_UP)
	CastTension.turn_in_body(skeleton, &"clavicle_l", Vector3.UP, hold * STRETCH_SHOULDERS_BACK)
	CastTension.turn_in_body(skeleton, &"clavicle_r", Vector3.UP, -hold * STRETCH_SHOULDERS_BACK)
	CastTension.turn_in_body(skeleton, &"upperarm_l", Vector3.RIGHT, hold * STRETCH_ARMS_BACK)
	CastTension.turn_in_body(skeleton, &"upperarm_r", Vector3.RIGHT, hold * STRETCH_ARMS_BACK)
	CastTension.turn_in_body(skeleton, &"upperarm_l", Vector3.BACK, hold * STRETCH_ARMS_OUT)
	CastTension.turn_in_body(skeleton, &"upperarm_r", Vector3.BACK, -hold * STRETCH_ARMS_OUT)


func _pose_head_lead(skeleton: Skeleton3D) -> void:
	CastTension.turn_in_body(skeleton, &"neck_01", Vector3.UP, head_lead * LEAD_NECK_SHARE)
	CastTension.turn_in_body(skeleton, &"Head", Vector3.UP, head_lead * (1.0 - LEAD_NECK_SHARE))


## O quadril desce e o tronco dobra junto; os joelhos dobram depois, em _plant_foot.
func _pose_knee_dip(skeleton: Skeleton3D) -> void:
	var drop: float = knee_dip * DIP_SHARE * 2.0 * _leg_segment
	var fold: float = drop / _leg_segment

	_move_in_body(skeleton, &"pelvis", Vector3(0.0, -drop, 0.0))
	CastTension.turn_in_body(skeleton, &"spine_01", Vector3.RIGHT, fold * DIP_CHEST_FOLD)
	CastTension.turn_in_body(skeleton, &"Head", Vector3.RIGHT, -fold * DIP_HEAD_COUNTER)


## Pé solto da troca de peso: um pouco à frente, calcanhar no ar, ponta no chão.
func _lift_heel(foot: Transform3D, hold: float) -> Transform3D:
	var toes_down: Basis = Basis(Vector3.RIGHT, SHIFT_TOES_DOWN * hold)
	var lift: Vector3 = SHIFT_HEEL_LIFT * hold * 2.0 * _leg_segment

	return Transform3D(toes_down * foot.basis, foot.origin + lift)


## IK de dois ossos: o joelho dobra (ou estica) até a distância do quadril ao pé ser a de
## target, a coxa gira até o pé chegar lá e o pé volta à rotação de target.
func _plant_foot(skeleton: Skeleton3D, leg: Array[StringName], target: Transform3D) -> void:
	var thigh: int = skeleton.find_bone(leg[0])
	var calf: int = skeleton.find_bone(leg[1])
	var foot: int = skeleton.find_bone(leg[2])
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
	CastTension.turn_in_body(skeleton, leg[1], hinge, bend)
	ankle = skeleton.get_bone_global_pose(foot).origin
	swing = Quaternion((ankle - hip).normalized(), (target.origin - hip).normalized())

	if swing.get_angle() > 1e-5:
		CastTension.turn_in_body(skeleton, leg[0], swing.get_axis().normalized(), swing.get_angle())

	calf_turn = skeleton.get_bone_global_pose(calf).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(
		foot, calf_turn.inverse() * target.basis.get_rotation_quaternion()
	)


## Ângulo de dentro do joelho com o quadril a reach do pé (lei dos cossenos).
func _knee_angle(thigh_length: float, shin_length: float, reach: float) -> float:
	var cosine: float = (
		(thigh_length * thigh_length + shin_length * shin_length - reach * reach)
		/ (2.0 * thigh_length * shin_length)
	)

	return acos(clampf(cosine, -1.0, 1.0))


## Move o osso offset no espaço do esqueleto (Y para cima, o rosto para +Z).
func _move_in_body(skeleton: Skeleton3D, bone_name: StringName, offset: Vector3) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var parent_basis: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis
	var pose_position: Vector3 = skeleton.get_bone_pose_position(bone)

	skeleton.set_bone_pose_position(bone, pose_position + parent_basis.inverse() * offset)


func _measure_leg_segment(skeleton: Skeleton3D) -> float:
	var thigh: float = skeleton.get_bone_rest(skeleton.find_bone(LEFT_LEG[1])).origin.length()
	var shin: float = skeleton.get_bone_rest(skeleton.find_bone(LEFT_LEG[2])).origin.length()

	return (thigh + shin) / 2.0
