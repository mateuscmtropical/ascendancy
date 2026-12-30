class_name DashPose
extends SkeletonModifier3D
## Coreografia própria de 4 fases do dash estilo DMC5 Trickster / Genshin Impact (sobre uma pose
## limpa de guarda, nunca um ciclo de corrida):
## 1) Antecipação (0,00-0,14): agacho explosivo de bloco de largada com pé dianteiro firme;
## 2) Estilingue / Arrancada (0,14-0,54): silhueta icônica mantida — quadril baixo sempre acima dos
##    joelhos, joelho dianteiro dobrado guiando, perna traseira esticada em diagonal atrás, tronco
##    a ~42-45° torcido liderando com o ombro esquerdo e braço/espada varrido aerodinamicamente;
## 3) Freada / Saída (0,54-0,86): pé dianteiro estende cravando o calcanhar à frente e o tronco
##    ergue visivelmente (~16°) absorvendo o momento (ou desenrola suave para a corrida);
## 4) Assentamento (0,86-1,00): retorno elástico à guarda.
## Fica desligado (active = false) fora do dash, custo zero.

enum Grip { UNARMED, ONE_HAND, TWO_HAND }

const HIPS_BONE: StringName = &"pelvis"
const SPINE_BONES: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]
const SPINE_SHARES: Array[float] = [0.42, 0.36, 0.22]
const NECK_BONES: Array[StringName] = [&"neck_01", &"Head"]
const NECK_SHARES: Array[float] = [-0.46, -0.5]
const TWIST_BONES: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03", &"neck_01", &"Head"]
const TWIST_SHARES: Array[float] = [0.35, 0.38, 0.27, -0.45, -0.5]

## Limites de cada fase do dash (fração 0..1 do tempo total).
const ANTIC_END: float = 0.14
const SURGE_END: float = 0.56
const BRAKE_END: float = 0.86

const RAMP_IN_SECONDS: float = 0.022
const RAMP_OUT_SECONDS: float = 0.11
const RELEASE_GRACE: float = 0.18
const LONGEST_STEP: float = 1.0 / 30.0
const REST_THRESHOLD: float = 0.004

## Influência geral da pose (0-1) e ângulo máximo de mergulho do tronco na arrancada (rad).
@export_range(0.0, 1.0, 0.05) var influence_scale: float = 1.0
@export_range(0.6, 1.6, 0.02) var surge_trunk_lean: float = 1.44
@export_range(0.1, 0.7, 0.02) var surge_trunk_twist: float = 0.48
@export_range(0.06, 0.24, 0.01) var surge_hips_drop: float = 0.15

var weight: float = 0.0

var _target_weight: float = 0.0
var _share: float = 0.0
var _grip: Grip = Grip.UNARMED
var _is_braking: bool = true
var _untold_seconds: float = 0.0
var _hips: int = -1
var _spine: PackedInt32Array = PackedInt32Array()
var _neck: PackedInt32Array = PackedInt32Array()
var _twist: PackedInt32Array = PackedInt32Array()
var _thigh_l: int = -1
var _calf_l: int = -1
var _foot_l: int = -1
var _thigh_r: int = -1
var _calf_r: int = -1
var _foot_r: int = -1
var _upperarm_l: int = -1
var _lowerarm_l: int = -1
var _upperarm_r: int = -1
var _lowerarm_r: int = -1


func _init() -> void:
	name = &"DashPose"
	active = false


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton != null:
		_bind_bones(new_skeleton)


func _bind_bones(skeleton: Skeleton3D) -> void:
	_hips = skeleton.find_bone(HIPS_BONE)
	_spine = _find_bones(skeleton, SPINE_BONES)
	_neck = _find_bones(skeleton, NECK_BONES)
	_twist = _find_bones(skeleton, TWIST_BONES)
	_thigh_l = skeleton.find_bone(&"thigh_l")
	_calf_l = skeleton.find_bone(&"calf_l")
	_foot_l = skeleton.find_bone(&"foot_l")
	_thigh_r = skeleton.find_bone(&"thigh_r")
	_calf_r = skeleton.find_bone(&"calf_r")
	_foot_r = skeleton.find_bone(&"foot_r")
	_upperarm_l = skeleton.find_bone(&"upperarm_l")
	_lowerarm_l = skeleton.find_bone(&"lowerarm_l")
	_upperarm_r = skeleton.find_bone(&"upperarm_r")
	_lowerarm_r = skeleton.find_bone(&"lowerarm_r")


## Chamado a cada passo do dash (share 0..1, pegada e se vai frear ao sair ou seguir correndo).
func drive(share: float, grip: Grip = Grip.UNARMED, is_braking: bool = true) -> void:
	_share = clampf(share, 0.0, 1.0)
	_grip = grip
	_is_braking = is_braking
	_untold_seconds = 0.0
	_target_weight = influence_scale
	active = true


## Solta suavemente quando o dash termina ou emenda em corrida/golpe.
func release() -> void:
	_target_weight = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var pace: float

	if skeleton == null:
		active = false
		return

	if _spine.is_empty():
		_bind_bones(skeleton)

	if _spine.is_empty():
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


## Avalia a pose das 4 fases (Antecipação -> Estilingue -> Freada -> Assentamento) no esqueleto.
func _apply_pose(skeleton: Skeleton3D) -> void:
	var p: Dictionary = _sample_phase(_share, _is_braking)
	var w: float = weight

	if _hips >= 0:
		var hips_shift: Vector3 = Vector3(0.0, -float(p["drop"]) * w, float(p["hips_z"]) * w)

		skeleton.set_bone_pose_position(
			_hips,
			(
				skeleton.get_bone_pose_position(_hips)
				+ BattleBreath.above(skeleton, _hips) * hips_shift
			)
		)

	var lean: float = float(p["lean"]) * w
	var twist: float = float(p["twist"]) * w

	_turn_group(skeleton, _spine, SPINE_SHARES, Vector3.RIGHT, lean)
	_turn_group(skeleton, _neck, NECK_SHARES, Vector3.RIGHT, lean)
	_turn_group(skeleton, _twist, TWIST_SHARES, Vector3.UP, twist)

	# Perna da frente (esquerda): coxa sobe (-X), joelho dobra (+X), pé acompanha nivelado.
	_turn_bone(skeleton, _thigh_l, Vector3.RIGHT, float(p["thigh_l"]) * w)
	_turn_bone(skeleton, _calf_l, Vector3.RIGHT, float(p["calf_l"]) * w)
	_turn_bone(skeleton, _foot_l, Vector3.RIGHT, float(p["foot_l"]) * w)

	# Perna de trás (direita): estica em diagonal impulsionando (+X), nunca deitando a canela.
	_turn_bone(skeleton, _thigh_r, Vector3.RIGHT, float(p["thigh_r"]) * w)
	_turn_bone(skeleton, _calf_r, Vector3.RIGHT, float(p["calf_r"]) * w)
	_turn_bone(skeleton, _foot_r, Vector3.RIGHT, float(p["foot_r"]) * w)

	_apply_arms(skeleton, float(p["arm_surge"]) * w, float(p["arm_brake"]) * w)


func _apply_arms(skeleton: Skeleton3D, surge: float, brake: float) -> void:
	if _grip == Grip.TWO_HAND:
		# Em duas mãos, preserva a pegada firme no cabo (TwoHandGrip) e recua ligeiro o ombro.
		_turn_bone(skeleton, _upperarm_r, Vector3.RIGHT, 0.12 * surge - 0.1 * brake)
		return

	if _grip == Grip.ONE_HAND:
		# Espada + broquel (estilo Genshin/DMC): braço esquerdo projeta à frente e espada varre
		# em diagonal baixa ao lado do quadril; na freada abre equilibrando.
		_turn_bone(skeleton, _upperarm_r, Vector3.RIGHT, -0.22 * surge - 0.28 * brake)
		_turn_bone(skeleton, _upperarm_r, Vector3.FORWARD, -0.26 * surge - 0.2 * brake)
		_turn_bone(skeleton, _lowerarm_r, Vector3.RIGHT, -0.18 * surge - 0.14 * brake)
		_turn_bone(skeleton, _upperarm_l, Vector3.RIGHT, -0.3 * surge - 0.14 * brake)
		_turn_bone(skeleton, _upperarm_l, Vector3.UP, -0.22 * surge)
		return

	# Desarmado (estilo DMC5 Trickster / Genshin): braço direito varrido em diagonal baixa ao lado
	# do quadril, braço esquerdo compacto guiando à frente; na freada ambos abrem equilibrando.
	_turn_bone(skeleton, _upperarm_r, Vector3.RIGHT, -0.24 * surge - 0.26 * brake)
	_turn_bone(skeleton, _upperarm_r, Vector3.FORWARD, -0.26 * surge - 0.28 * brake)
	_turn_bone(skeleton, _lowerarm_r, Vector3.RIGHT, -0.22 * surge - 0.24 * brake)
	_turn_bone(skeleton, _upperarm_l, Vector3.RIGHT, -0.46 * surge - 0.26 * brake)
	_turn_bone(skeleton, _upperarm_l, Vector3.FORWARD, 0.16 * surge + 0.26 * brake)
	_turn_bone(skeleton, _lowerarm_l, Vector3.RIGHT, -0.76 * surge - 0.22 * brake)


func _sample_phase(share: float, is_braking: bool) -> Dictionary:
	var is_armed: bool = _grip != Grip.UNARMED
	var drop: float = surge_hips_drop * (0.6 if is_armed else 1.0)
	var lean: float = surge_trunk_lean * (0.72 if is_armed else 1.0)

	# Pose 0: Antecipação (agacho de largada rápido)
	var p_antic: Dictionary = {
		"drop": drop * 1.25,
		"hips_z": 0.02,
		"lean": lean * 0.78,
		"twist": -surge_trunk_twist * 0.65,
		"thigh_l": -0.42 if is_armed else -0.68,
		"calf_l": 0.68 if is_armed else 0.88,
		"foot_l": -0.18,
		"thigh_r": 0.22 if is_armed else 0.42,
		"calf_r": 0.16 if is_armed else 0.22,
		"foot_r": -0.15,
		"arm_surge": 0.65,
		"arm_brake": 0.0,
	}
	# Pose 1: Estilingue / Arrancada DMC5/Genshin (tronco ~38-41°, quadril sempre acima dos
	# joelhos, perna de trás esticada em diagonal impulsionando, perna da frente dobrada guiando).
	var p_surge: Dictionary = {
		"drop": drop,
		"hips_z": 0.08,
		"lean": lean,
		"twist": -surge_trunk_twist,
		"thigh_l": -0.46 if is_armed else -0.76,
		"calf_l": 0.62 if is_armed else 0.84,
		"foot_l": -0.16,
		"thigh_r": 0.46 if is_armed else 0.66,
		"calf_r": -0.14 if is_armed else 0.04,
		"foot_r": -0.22,
		"arm_surge": 1.0,
		"arm_brake": 0.0,
	}
	# Pose 2: Freada atlética (pé da frente estende e crava, tronco ergue absorvendo o momento).
	var p_brake: Dictionary = (
		{
			"drop": drop * 0.38,
			"hips_z": -0.04,
			"lean": 0.1 if is_armed else 0.34,
			"twist": 0.22,
			"thigh_l": -0.36 if is_armed else -0.58,
			"calf_l": 0.1 if is_armed else 0.24,
			"foot_l": 0.22,
			"thigh_r": -0.1 if is_armed else 0.14,
			"calf_r": 0.16 if is_armed else 0.28,
			"foot_r": -0.1,
			"arm_surge": 0.0,
			"arm_brake": 1.0,
		}
		if is_braking
		else {
			"drop": drop * 0.32,
			"hips_z": 0.04,
			"lean": 0.26 if is_armed else 0.48,
			"twist": -0.12,
			"thigh_l": -0.32 if is_armed else -0.52,
			"calf_l": 0.24 if is_armed else 0.42,
			"foot_l": 0.05,
			"thigh_r": 0.22 if is_armed else 0.38,
			"calf_r": 0.2 if is_armed else 0.32,
			"foot_r": -0.16,
			"arm_surge": 0.35,
			"arm_brake": 0.25,
		}
	)
	# Pose 3: Retorno elástico para a guarda
	var p_rest: Dictionary = {
		"drop": 0.0,
		"hips_z": 0.0,
		"lean": 0.0,
		"twist": 0.0,
		"thigh_l": 0.0,
		"calf_l": 0.0,
		"foot_l": 0.0,
		"thigh_r": 0.0,
		"calf_r": 0.0,
		"foot_r": 0.0,
		"arm_surge": 0.0,
		"arm_brake": 0.0,
	}

	if share < ANTIC_END:
		return _blend_dict(p_antic, p_surge, smoothstep(0.0, ANTIC_END, share))
	if share < SURGE_END:
		return p_surge
	if share < BRAKE_END:
		return _blend_dict(p_surge, p_brake, smoothstep(SURGE_END, BRAKE_END, share))

	return _blend_dict(p_brake, p_rest, smoothstep(BRAKE_END, 1.0, share))


static func _blend_dict(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {}

	for key in a:
		out[key] = lerpf(float(a[key]), float(b[key]), t)

	return out


static func _turn_bone(skeleton: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if bone >= 0 and absf(angle) > 0.0005:
		CastTension.turn_bone_in_body(skeleton, bone, axis, angle)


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
