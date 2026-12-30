class_name DashPose
extends SkeletonModifier3D
## Sequência própria de 4 fases do dash calibrada quadro a quadro a 60 fps em
## genshin-run-and-dash-comparison.mp4 (sem pose congelada nem pés deslizando parados):
## 1) Arrancada baixa (0,00-0,24): quadril afunda, tronco mergulha forte (~40°), perna esquerda
##    avança dobrada enquanto a direita empurra esticada atrás, e os braços varrem para trás;
## 2) Troca explosiva de perna (0,24-0,52): as pernas invertem depressa — perna direita sobe à
##    frente e perna esquerda estica atrás impulsionando — tronco ainda fundo com torção invertida;
## 3) Segunda passada subindo (0,52-0,76): perna esquerda retorna à frente e direita impulsiona,
##    tronco ergue suave (~28°) e braços voltam para a frente preparando a saída;
## 4) Saída contínua / Freada curta (0,76-1,00): se correndo, emenda fluido na passada sem pulo
##    de pose; se parando, planta o pé dianteiro e ergue o tronco (~14°) em freada curta.
## Fica desligado (active = false) fora do dash, custo zero.

enum Grip { UNARMED, ONE_HAND, TWO_HAND }

const HIPS_BONE: StringName = &"pelvis"
const SPINE_BONES: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]
const SPINE_SHARES: Array[float] = [0.42, 0.36, 0.22]
const NECK_BONES: Array[StringName] = [&"neck_01", &"Head"]
const NECK_SHARES: Array[float] = [-0.46, -0.5]
const TWIST_BONES: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03", &"neck_01", &"Head"]
const TWIST_SHARES: Array[float] = [0.35, 0.38, 0.27, -0.45, -0.5]

## Marcos das 4 fases contínuas do dash (nunca congela em platô estático).
const PHASE_1_END: float = 0.24
const PHASE_2_END: float = 0.52
const PHASE_3_END: float = 0.76

const RAMP_IN_SECONDS: float = 0.025
const RAMP_OUT_SECONDS: float = 0.14
const RELEASE_GRACE: float = 0.18
const LONGEST_STEP: float = 1.0 / 30.0
const REST_THRESHOLD: float = 0.004

## Influência geral da pose (0-1) e inclinação máxima do tronco na arrancada (rad).
@export_range(0.0, 1.0, 0.05) var influence_scale: float = 1.0
@export_range(0.6, 1.6, 0.02) var surge_trunk_lean: float = 1.18
@export_range(0.1, 0.6, 0.02) var surge_trunk_twist: float = 0.3
@export_range(0.06, 0.24, 0.01) var surge_hips_drop: float = 0.14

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


## Chamado a cada passo do dash (share 0..1, pegada e se vai frear ao sair ou emendar corrida).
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

	_turn_bone(skeleton, _thigh_l, Vector3.RIGHT, float(p["thigh_l"]) * w)
	_turn_bone(skeleton, _calf_l, Vector3.RIGHT, float(p["calf_l"]) * w)
	_turn_bone(skeleton, _foot_l, Vector3.RIGHT, float(p["foot_l"]) * w)

	_turn_bone(skeleton, _thigh_r, Vector3.RIGHT, float(p["thigh_r"]) * w)
	_turn_bone(skeleton, _calf_r, Vector3.RIGHT, float(p["calf_r"]) * w)
	_turn_bone(skeleton, _foot_r, Vector3.RIGHT, float(p["foot_r"]) * w)

	_apply_arms(skeleton, float(p["arms_back"]) * w, float(p["arm_swing"]) * w)


func _apply_arms(skeleton: Skeleton3D, back: float, swing: float) -> void:
	if _grip == Grip.TWO_HAND:
		# Duas mãos: preserva TwoHandGrip no cabo e acompanha leve o balanço da passada.
		_turn_bone(skeleton, _upperarm_r, Vector3.RIGHT, -0.1 * back + 0.08 * swing)
		return

	if _grip == Grip.ONE_HAND:
		# Armado 1M + broquel: inclinação do tronco já leva o ombro direito para trás; baixamos
		# o braço da espada (-0,38) para rente ao quadril enquanto o broquel protege compacto.
		_turn_bone(skeleton, _upperarm_r, Vector3.RIGHT, -0.38 * back + 0.16 * swing)
		_turn_bone(skeleton, _upperarm_r, Vector3.FORWARD, -0.22 * back)
		_turn_bone(skeleton, _lowerarm_r, Vector3.RIGHT, 0.2 * back)
		_turn_bone(skeleton, _upperarm_l, Vector3.RIGHT, -0.38 * back - 0.24 * swing)
		_turn_bone(skeleton, _upperarm_l, Vector3.UP, -0.2 * back)
		return

	# Desarmado (estilo Genshin Impact): a inclinação frontal do tronco (~44°) já joga os ombros
	# para trás; compensamos o direito (-0,50) e puxamos o esquerdo (+0,18) para OS DOIS braços
	# varrerem simétricos para trás e para baixo rente ao quadril (nunca acima dos ombros), e
	# na saída entram no balanço alternado natural da corrida.
	_turn_bone(
		skeleton, _upperarm_r, Vector3.RIGHT, -0.5 * back + 0.34 * swing - 0.16 * maxf(0.0, swing)
	)
	_turn_bone(skeleton, _upperarm_r, Vector3.FORWARD, -0.2 * back)
	_turn_bone(skeleton, _lowerarm_r, Vector3.RIGHT, 0.34 * back - 0.55 * maxf(0.0, -swing))
	_turn_bone(skeleton, _upperarm_l, Vector3.RIGHT, 0.18 * back - 0.85 * swing)
	_turn_bone(skeleton, _upperarm_l, Vector3.FORWARD, 0.2 * back)
	_turn_bone(skeleton, _lowerarm_l, Vector3.RIGHT, 0.26 * back - 0.65 * maxf(0.0, swing))


func _sample_phase(share: float, is_braking: bool) -> Dictionary:
	var is_armed: bool = _grip != Grip.UNARMED
	var drop: float = surge_hips_drop * (0.68 if is_armed else 1.0)
	var lean: float = surge_trunk_lean * (0.8 if is_armed else 1.0)

	# Fase 0 (t=0,00): agacho explosivo inicial antes de lançar a primeira passada.
	var p0_launch: Dictionary = {
		"drop": drop * 1.15,
		"hips_z": 0.02,
		"lean": lean * 0.8,
		"twist": -surge_trunk_twist * 0.65,
		"thigh_l": -0.34 if is_armed else -0.52,
		"calf_l": 0.56 if is_armed else 0.72,
		"foot_l": -0.14,
		"thigh_r": 0.2 if is_armed else 0.34,
		"calf_r": 0.22 if is_armed else 0.26,
		"foot_r": -0.14,
		"arms_back": 0.8,
		"arm_swing": 0.0,
	}
	# Fase 1 (t~0,09s, Genshin 0,617s): passada esquerda baixa à frente, direita esticada
	# empurrando atrás, tronco mergulhado (~44°), dois braços varridos baixos atrás.
	var p1_left_drive: Dictionary = {
		"drop": drop,
		"hips_z": 0.07,
		"lean": lean,
		"twist": -surge_trunk_twist,
		"thigh_l": -0.5 if is_armed else -0.78,
		"calf_l": 0.68 if is_armed else 0.86,
		"foot_l": -0.14,
		"thigh_r": 0.44 if is_armed else 0.62,
		"calf_r": -0.02 if is_armed else 0.12,
		"foot_r": -0.2,
		"arms_back": 1.0,
		"arm_swing": -0.1,
	}
	# Fase 2 (t~0,20s, Genshin 0,700s): TROCA RÁPIDA DE PERNA — direita sobe explosiva à
	# frente e esquerda estica atrás impulsionando! Tronco continua fundo e torce para o outro lado.
	var p2_right_drive: Dictionary = {
		"drop": drop * 0.84,
		"hips_z": 0.06,
		"lean": lean * 0.94,
		"twist": surge_trunk_twist,
		"thigh_l": 0.92 if is_armed else 0.88,
		"calf_l": 0.18 if is_armed else 0.16,
		"foot_l": -0.22,
		"thigh_r": -1.16 if is_armed else -1.14,
		"calf_r": 1.0 if is_armed else 1.02,
		"foot_r": -0.14,
		"arms_back": 0.92,
		"arm_swing": 0.12,
	}
	# Fase 3 (t~0,29s, Genshin 0,783s): segunda passada esquerda subindo à frente enquanto o
	# tronco ergue suave (~31°) e os braços voltam à frente — emenda natural com a corrida!
	var p3_rise_stride: Dictionary = {
		"drop": drop * 0.44,
		"hips_z": 0.04,
		"lean": lean * 0.66,
		"twist": -surge_trunk_twist * 0.55,
		"thigh_l": -0.44 if is_armed else -0.64,
		"calf_l": 0.48 if is_armed else 0.62,
		"foot_l": -0.06,
		"thigh_r": 0.34 if is_armed else 0.48,
		"calf_r": 0.14 if is_armed else 0.24,
		"foot_r": -0.16,
		"arms_back": 0.22,
		"arm_swing": -0.5,
	}
	# Fase 4 (t~0,38s, Genshin 0,867s): freada curta firme se parando, ou passada aberta direita
	# casando com Sprint/Jog_Fwd (sem pulo de pose) se continuar correndo.
	var p4_exit: Dictionary = (
		{
			"drop": drop * 0.16,
			"hips_z": -0.02,
			"lean": 0.16 if is_armed else 0.24,
			"twist": 0.1,
			"thigh_l": -0.26 if is_armed else -0.36,
			"calf_l": 0.14 if is_armed else 0.2,
			"foot_l": 0.12,
			"thigh_r": -0.06 if is_armed else 0.06,
			"calf_r": 0.14 if is_armed else 0.2,
			"foot_r": -0.04,
			"arms_back": 0.0,
			"arm_swing": 0.12,
		}
		if is_braking
		else {
			"drop": drop * 0.18,
			"hips_z": 0.04,
			"lean": lean * 0.48,
			"twist": 0.18,
			"thigh_l": 0.68 if is_armed else 0.74,
			"calf_l": 0.22 if is_armed else 0.26,
			"foot_l": -0.16,
			"thigh_r": -1.08 if is_armed else -1.08,
			"calf_r": 0.84 if is_armed else 0.88,
			"foot_r": -0.1,
			"arms_back": 0.0,
			"arm_swing": 0.65,
		}
	)

	if share < PHASE_1_END:
		return _blend_dict(p0_launch, p1_left_drive, smoothstep(0.0, PHASE_1_END, share))
	if share < PHASE_2_END:
		return _blend_dict(
			p1_left_drive, p2_right_drive, smoothstep(PHASE_1_END, PHASE_2_END, share)
		)
	if share < PHASE_3_END:
		return _blend_dict(
			p2_right_drive, p3_rise_stride, smoothstep(PHASE_2_END, PHASE_3_END, share)
		)

	return _blend_dict(p3_rise_stride, p4_exit, smoothstep(PHASE_3_END, 1.0, share))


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
