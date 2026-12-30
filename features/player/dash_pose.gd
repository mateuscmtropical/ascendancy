class_name DashPose
extends SkeletonModifier3D
## Postura baixa e aerodinâmica do dash estilo DMC/Genshin por cima do clipe da esquiva: afunda o
## quadril no arranco, projeta o peito para a frente mantendo a cabeça nivelada no rumo do salto e
## dá uma leve torção de ombro líder. Fica desligado (active = false) fora do dash, com custo zero.

## Fração da inclinação para a frente por osso; pescoço e cabeça devolvem quase tudo.
const LEAN_SHARES: Dictionary[StringName, float] = {
	&"pelvis": 0.42, &"spine_01": 0.34, &"spine_02": 0.24, &"neck_01": -0.45, &"Head": -0.48
}
## Torção do tronco para liderar com o ombro esquerdo, afinando a silhueta no arranco.
const TWIST_SHARES: Dictionary[StringName, float] = {
	&"pelvis": -0.35, &"spine_01": 0.55, &"spine_02": 0.45, &"neck_01": -0.45
}
const ARMS: Array[StringName] = [&"upperarm_l", &"upperarm_r"]

## Inclinação aerodinâmica máxima (rad) e torção de ombro líder (rad), calibradas na ref Genshin
## (genshin-run-and-dash-comparison.mp4: mergulho fundo em 0,05-0,15 s, subindo já em 0,20 s).
const FORWARD_LEAN: float = 0.5
const SHOULDER_TWIST: float = 0.2
## Afundamento extra do quadril (m): fundo na arrancada (0,05-0,10 s), como o agacho de largada.
const UNARMED_DROP: float = 0.1
const ARMED_DROP: float = 0.24
## Recolhimento dos braços abertos no Dodge_Forward desarmado (rad).
const ARM_TUCK: float = 0.25
## Entrada quase instantânea (pico em ~0,03-0,05 s) e saída suave para emendar corrida/golpe.
const RAMP_IN_SECONDS: float = 0.025
const RAMP_OUT_SECONDS: float = 0.1
const RISE_START_SHARE: float = 0.45
const RELEASE_GRACE: float = 0.18
const LONGEST_STEP: float = 1.0 / 30.0
const REST_THRESHOLD: float = 0.004

var weight: float = 0.0

var _target_weight: float = 0.0
var _drop_depth: float = UNARMED_DROP
var _tuck_arms: bool = true
var _untold_seconds: float = 0.0
var _lean_bones: PackedInt32Array = PackedInt32Array()
var _twist_bones: PackedInt32Array = PackedInt32Array()
var _arm_bones: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	name = &"DashPose"
	active = false


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton != null:
		_bind_bones(new_skeleton)


func _bind_bones(skeleton: Skeleton3D) -> void:
	_lean_bones = _find_bones(skeleton, LEAN_SHARES.keys())
	_twist_bones = _find_bones(skeleton, TWIST_SHARES.keys())
	_arm_bones = _find_bones(skeleton, ARMS)


## Chamado a cada passo do dash (share de 0 no início a 1 no fim): segura fundo até 0,45 e sobe
## suave já preparando a passada de corrida, como no dash do Genshin Impact.
func drive(share: float, is_armed: bool) -> void:
	var tail: float = clampf(inverse_lerp(1.0, RISE_START_SHARE, share), 0.0, 1.0)

	_untold_seconds = 0.0
	_drop_depth = ARMED_DROP if is_armed else UNARMED_DROP
	_tuck_arms = not is_armed
	_target_weight = tail
	active = true


## Solta suavemente quando o dash termina ou emenda direto em corrida/golpe.
func release() -> void:
	_target_weight = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var pace: float

	if skeleton == null:
		active = false

		return

	if _lean_bones.is_empty():
		_bind_bones(skeleton)

	if _lean_bones.is_empty():
		active = false

		return

	var step: float = minf(delta, LONGEST_STEP)

	_untold_seconds += step

	if _untold_seconds > RELEASE_GRACE:
		_target_weight = 0.0

	pace = RAMP_IN_SECONDS if _target_weight > weight else RAMP_OUT_SECONDS
	weight = move_toward(weight, _target_weight, step / maxf(pace, 0.001))

	if weight < REST_THRESHOLD and _target_weight < REST_THRESHOLD:
		weight = 0.0
		active = false

		return

	_apply_pose(skeleton)


func _apply_pose(skeleton: Skeleton3D) -> void:
	var hips: int = _lean_bones[0]
	var lean_angle: float = FORWARD_LEAN * weight
	var twist_angle: float = SHOULDER_TWIST * weight

	if hips >= 0:
		skeleton.set_bone_pose_position(
			hips,
			(
				skeleton.get_bone_pose_position(hips)
				+ (
					BattleBreath.above(skeleton, hips)
					* Vector3(0.0, -_drop_depth * weight, 0.08 * weight)
				)
			)
		)

	_turn_group(skeleton, _lean_bones, LEAN_SHARES.values(), Vector3.RIGHT, lean_angle)
	_turn_group(skeleton, _twist_bones, TWIST_SHARES.values(), Vector3.UP, twist_angle)

	if _tuck_arms and _arm_bones.size() == 2:
		if _arm_bones[0] >= 0:
			CastTension.turn_bone_in_body(
				skeleton, _arm_bones[0], Vector3(0.35, -0.94, 0.0).normalized(), ARM_TUCK * weight
			)
		if _arm_bones[1] >= 0:
			CastTension.turn_bone_in_body(
				skeleton, _arm_bones[1], Vector3(0.35, 0.94, 0.0).normalized(), ARM_TUCK * weight
			)


static func _turn_group(
	skeleton: Skeleton3D, bones: PackedInt32Array, shares: Array, axis: Vector3, angle: float
) -> void:
	for index in bones.size():
		if bones[index] >= 0:
			CastTension.turn_bone_in_body(
				skeleton, bones[index], axis, angle * float(shares[index])
			)


static func _find_bones(skeleton: Skeleton3D, names: Array) -> PackedInt32Array:
	return PackedInt32Array(names.map(skeleton.find_bone))
