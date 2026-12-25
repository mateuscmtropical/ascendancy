class_name CastTension
extends SkeletonModifier3D
## Força no corpo por cima dos gestos de magia (SpellCaster): quanto mais a carga junta, mais os
## ombros sobem e o tronco treme segurando o poder; no disparo um coice joga o tronco para trás
## (mola criticamente amortecida, do tamanho da carga) e ele volta. Só do quadril para cima: os pés
## continuam onde o clipe os planta. Filho do Skeleton3D, sempre o último modificador (depois do
## UpperBodyOverlay, que reescreve o tronco); sem carga nem coice fica inativo.

## Giro máximo (rad) dos ombros na carga cheia e amplitude do tremor (cresce com o quadrado dela).
const SHOULDER_RISE: float = 0.12
const TREMBLE: float = 0.035
const TREMBLE_HZ: Vector3 = Vector3(9.0, 13.0, 7.0)
## Coice: giro para trás (rad) de cada osso do tronco por unidade de coice e rigidez da mola.
const RECOIL_BEND: float = 0.16
const RECOIL_STIFFNESS: float = 140.0
## Coice abaixo disso e carga zero: nada a fazer.
const REST: float = 0.001
## Passo máximo da mola: num quadro travado ela não explode.
const LONGEST_STEP: float = 1.0 / 30.0
const SHOULDER_BONES: Array[StringName] = [&"clavicle_l", &"clavicle_r"]
const TRUNK_BONES: Array[StringName] = [&"spine_02", &"spine_03"]

## Carga de 0 a 1 que o corpo está segurando agora (posta por quem anima o gesto).
var charge: float = 0.0:
	set(value):
		charge = clampf(value, 0.0, 1.0)
		active = active or charge > REST

var _seconds: float = 0.0
var _recoil: float = 0.0
var _recoil_speed: float = 0.0


func _ready() -> void:
	active = false


## Coice do disparo, de 0 (carga fraca) a 1 (cheia): o tronco vai para trás e volta sozinho.
func recoil(strength: float) -> void:
	_recoil_speed -= strength * sqrt(RECOIL_STIFFNESS) * 2.2
	active = true


func recoil_amount() -> float:
	return -_recoil


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var step: float = minf(delta, LONGEST_STEP)
	var damping: float = 2.0 * sqrt(RECOIL_STIFFNESS)
	var shake: float = TREMBLE * charge * charge
	var wobble: Vector3 = Vector3(
		sin(_seconds * TAU * TREMBLE_HZ.x),
		sin(_seconds * TAU * TREMBLE_HZ.y + 1.3),
		sin(_seconds * TAU * TREMBLE_HZ.z + 2.1)
	)

	_seconds += step
	_recoil_speed += (-RECOIL_STIFFNESS * _recoil - damping * _recoil_speed) * step
	_recoil += _recoil_speed * step
	turn_in_body(skeleton, SHOULDER_BONES[0], Vector3.BACK, SHOULDER_RISE * charge)
	turn_in_body(skeleton, SHOULDER_BONES[1], Vector3.BACK, -SHOULDER_RISE * charge)

	for bone_name in TRUNK_BONES:
		turn_in_body(skeleton, bone_name, Vector3.RIGHT, _recoil * RECOIL_BEND + wobble.x * shake)
		turn_in_body(skeleton, bone_name, Vector3.UP, wobble.y * shake)

	turn_in_body(skeleton, &"Head", Vector3.FORWARD, wobble.z * shake)

	if charge <= REST and absf(_recoil) < REST and absf(_recoil_speed) < REST:
		_recoil = 0.0
		_recoil_speed = 0.0
		active = false


## Gira o osso angle radianos em volta de axis, eixo do espaço do esqueleto (o corpo: Y para
## cima, o rosto para +Z), sobre a própria junta (também usado pelo BodyAccents).
static func turn_in_body(
	skeleton: Skeleton3D, bone_name: StringName, axis: Vector3, angle: float
) -> void:
	turn_bone_in_body(skeleton, skeleton.find_bone(bone_name), axis, angle)


static func turn_bone_in_body(
	skeleton: Skeleton3D, bone: int, axis: Vector3, angle: float
) -> void:
	var parent_turn: Quaternion = Quaternion.IDENTITY
	var bone_turn: Quaternion = skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var parent: int = skeleton.get_bone_parent(bone)

	if parent >= 0:
		parent_turn = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()

	skeleton.set_bone_pose_rotation(
		bone, parent_turn.inverse() * Quaternion(axis, angle) * bone_turn
	)
