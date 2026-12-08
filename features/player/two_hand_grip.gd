class_name TwoHandGrip
extends Node
## A mão esquerda quando não há escudo (pedido do dono, 08/12: sem escudo o corpo ficava na pose
## de escudo, e o botão direito devia pôr a espada nas duas mãos e bater mais forte). Sem clipe
## novo: o braço esquerdo vai por IK de dois ossos (TwoBoneIK3D, como o alaúde do menestrel):
## - duas mãos (toggle no botão direito): o golpe com GRIP_POWER; parado na guarda de luta as
##   duas mãos vão ao cabo à frente da barriga (a direita também por IK: no clipe a espada pende
##   do lado); golpeando, a esquerda segue o cabo enquanto o alcança;
## - uma mão só: na guarda de luta (melee/Sword_Idle, a pose do escudo) a mão descansa ao lado do
##   quadril; nos outros clipes o braço segue o clipe.
## WeaponHands liga o IK ao esqueleto e à espada de agora (attach) toda vez que põe as armas.

const GRIP_POWER: float = 1.3
const GUARD_ANIMATION: StringName = &"melee/Sword_Idle"
const ARM_BONES: Array[String] = ["upperarm_l", "lowerarm_l", "hand_l"]
const RIGHT_ARM_BONES: Array[String] = ["upperarm_r", "lowerarm_r", "hand_r"]
## Do marcador de pegada da espada para o pomo (eixo -Y da arma, m): onde a mão esquerda segura.
const HILT_OFFSET: Vector3 = Vector3(0.0, -0.085, 0.0)
## No quadro do modelo (+X esquerda dele, +Y cima, +Z frente, m a partir dos pés): mão solta ao
## lado do quadril e o ponto para onde o cotovelo é puxado em cada caso.
const REST_HAND: Vector3 = Vector3(0.28, 0.92, 0.08)
const REST_ELBOW: Vector3 = Vector3(0.55, 1.0, -0.3)
const HILT_ELBOW: Vector3 = Vector3(0.6, 0.8, 0.3)
## Guarda de duas mãos: os pulsos um sobre o outro no cabo, à frente da barriga, e os cotovelos.
const GUARD_RIGHT_HAND: Vector3 = Vector3(-0.04, 1.08, 0.36)
const GUARD_LEFT_HAND: Vector3 = Vector3(0.04, 1.0, 0.33)
const GUARD_RIGHT_ELBOW: Vector3 = Vector3(-0.6, 0.8, 0.1)
const GUARD_LEFT_ELBOW: Vector3 = Vector3(0.6, 0.8, 0.1)
## O cabo longe do ombro (a espada baixa do lado, ou no meio do golpe) o braço não alcança: o IK
## some aos poucos entre estas frações do comprimento do braço, em vez de esticá-lo pelo corpo.
const REACH_SHARE: Vector2 = Vector2(1.15, 0.98)

var is_two_handed: bool = false

var _model: CharacterModel
var _ik: TwoBoneIK3D
var _guard_ik: TwoBoneIK3D
var _guard_right: Node3D
var _guard_left: Node3D
var _guard_pole: Node3D
var _hilt: Node3D
var _rest: Node3D
var _pole: Node3D
var _arm_length: float = 0.0


func _init() -> void:
	name = &"TwoHandGrip"


## Quanto o golpe ganha pela pegada de agora.
func power() -> float:
	return GRIP_POWER if is_two_handed else 1.0


## Liga o braço esquerdo à espada na mão (sword) do corpo de model; null em sword desliga tudo.
func attach(model: CharacterModel, sword: Node3D) -> void:
	detach()

	if sword == null:
		return

	_model = model
	_hilt = _marker(sword, sword.find_child(WeaponHands.GRIP_MARKER, true, false).position)
	_hilt.position += HILT_OFFSET
	_rest = _marker(model, REST_HAND)
	_pole = _marker(model, REST_ELBOW)
	_guard_right = _marker(model, GUARD_RIGHT_HAND)
	_guard_left = _marker(model, GUARD_LEFT_HAND)
	_guard_pole = _marker(model, GUARD_RIGHT_ELBOW)
	# A direita antes: a esquerda resolve por cima do braço da espada já no lugar.
	_guard_ik = _arm_ik(model.skeleton(), "RightArmGuard", RIGHT_ARM_BONES, _guard_pole)
	_guard_ik.set_target_node(0, _guard_ik.get_path_to(_guard_right))
	_ik = _arm_ik(model.skeleton(), "LeftArmGrip", ARM_BONES, _pole)
	_arm_length = _length_of_arm(model.skeleton())


func detach() -> void:
	for node: Node in [_ik, _guard_ik, _hilt, _rest, _pole, _guard_right, _guard_left, _guard_pole]:
		if is_instance_valid(node):
			node.queue_free()

	_ik = null


func _process(_delta: float) -> void:
	var in_guard: bool
	var target: Node3D

	if not is_instance_valid(_ik):
		return

	in_guard = _model.current_animation() == GUARD_ANIMATION
	_guard_ik.active = is_two_handed and in_guard
	_ik.active = is_two_handed or in_guard

	if not _ik.active:
		return

	target = _rest

	if is_two_handed:
		target = _guard_left if in_guard else _hilt

	_ik.set_target_node(0, _ik.get_path_to(target))
	_ik.influence = _reach_of(_hilt) if target == _hilt else 1.0
	_pole.position = REST_ELBOW if target == _rest else HILT_ELBOW
	_pole.position = GUARD_LEFT_ELBOW if target == _guard_left else _pole.position


## 1 com o alvo ao alcance do ombro, 0 longe demais (REACH_SHARE).
func _reach_of(target: Node3D) -> float:
	var skeleton: Skeleton3D = _model.skeleton()
	var shoulder: Vector3 = (
		skeleton.global_transform
		* skeleton.get_bone_global_pose(skeleton.find_bone(ARM_BONES[0])).origin
	)
	var distance: float = shoulder.distance_to(target.global_position)

	return smoothstep(_arm_length * REACH_SHARE.x, _arm_length * REACH_SHARE.y, distance)


## Ombro ao cotovelo mais cotovelo ao pulso, na pose de descanso.
static func _length_of_arm(skeleton: Skeleton3D) -> float:
	var points: Array = ARM_BONES.map(
		func(bone: String) -> Vector3:
			return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	)

	return points[0].distance_to(points[1]) + points[1].distance_to(points[2])


static func _arm_ik(
	skeleton: Skeleton3D, ik_name: String, bones: Array[String], pole: Node3D
) -> TwoBoneIK3D:
	var ik: TwoBoneIK3D = TwoBoneIK3D.new()

	ik.name = ik_name
	ik.active = false
	ik.setting_count = 1
	skeleton.add_child(ik)
	ik.set_root_bone_name(0, bones[0])
	ik.set_middle_bone_name(0, bones[1])
	ik.set_end_bone_name(0, bones[2])
	ik.set_pole_node(0, ik.get_path_to(pole))

	return ik


static func _marker(parent: Node3D, at: Vector3) -> Node3D:
	var marker: Node3D = Node3D.new()

	marker.position = at
	parent.add_child(marker)

	return marker
