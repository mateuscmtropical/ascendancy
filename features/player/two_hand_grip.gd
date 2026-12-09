class_name TwoHandGrip
extends Node
## A mão esquerda nas duas mãos quando a arma NÃO é espada. Os clipes melee/*_2H põem a palma
## esquerda CLIP_SPACING abaixo da direita, o lugar certo no cabo das espadas; clava, machado, maça
## e adaga têm a segunda pegada (marcador grip_off do glb) noutro ponto do cabo, onde o clipe deixa
## a mão no ar. Nelas o braço esquerdo vai por IK de dois ossos (TwoBoneIK3D, como o alaúde do
## menestrel) até o grip_off; nas espadas nada liga e o braço segue o clipe.
## A lança fica de fora: a segunda pegada dela está 48 cm atrás da mão direita, fora do alcance do
## braço nas poses de espada (medido: o IK esticado ainda fica a 21-39 cm). A mão segue o clipe,
## na haste logo atrás da direita, até a lança ter clipes próprios.
## Acha sozinho a arma na mão (osso WeaponHands.MAIN_BONE) enquanto WeaponHands diz duas mãos.

const ARM_BONES: Array[String] = ["upperarm_l", "lowerarm_l", "hand_l"]
const OFF_GRIP_MARKER: String = "grip_off"
## Onde os clipes de duas mãos põem a palma esquerda, abaixo da direita (tools_src/sword_rig.py,
## HILT_SPACING), e a folga até a qual o grip_off do glb conta como o mesmo ponto.
const CLIP_SPACING: float = 0.0875
const MAX_CLIP_MISMATCH: float = 0.02
## Segunda pegada mais longe que isto do ponto do clipe o braço não alcança (a lança).
const MAX_REACH_FROM_CLIP: float = 0.3
## No quadro do modelo (+X esquerda dele, +Y cima, +Z frente, m a partir dos pés): o ponto para
## onde o cotovelo é puxado.
const HILT_ELBOW: Vector3 = Vector3(0.6, 0.8, 0.3)

@export var player: Node3D
@export var model: CharacterModel

var _weapon: Node3D
var _ik: TwoBoneIK3D
var _hilt: Node3D
var _pole: Node3D


## Verdadeiro quando a segunda pegada da arma não cai onde os clipes de duas mãos põem a mão,
## mas fica ao alcance do braço dali.
static func needs_correction(weapon: Node3D) -> bool:
	var main_grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)
	var off_grip: Node3D = weapon.find_child(OFF_GRIP_MARKER, true, false)
	var mismatch: float

	if main_grip == null or off_grip == null:
		return false

	mismatch = off_grip.position.distance_to(main_grip.position + Vector3.DOWN * CLIP_SPACING)

	return mismatch > MAX_CLIP_MISMATCH and mismatch < MAX_REACH_FROM_CLIP


## Verdadeiro enquanto o IK leva a mão esquerda (duas mãos numa arma que não é espada).
func is_correcting() -> bool:
	return is_instance_valid(_ik) and _ik.active


## Liga o braço esquerdo à segunda pegada da arma na mão; null ou uma espada desliga tudo.
func attach(weapon: Node3D) -> void:
	detach()
	_weapon = weapon

	if weapon == null or not needs_correction(weapon):
		return

	_hilt = _marker(weapon, weapon.find_child(OFF_GRIP_MARKER, true, false).position)
	_pole = _marker(model, HILT_ELBOW)
	_ik = _arm_ik(model.skeleton(), "LeftArmGrip", ARM_BONES, _pole)
	_ik.set_target_node(0, _ik.get_path_to(_hilt))
	_ik.active = true


func detach() -> void:
	# Um a um: a arma solta leva o marcador junto, e nó já solto não entra em lista tipada.
	if is_instance_valid(_ik):
		_ik.queue_free()

	if is_instance_valid(_hilt):
		_hilt.queue_free()

	if is_instance_valid(_pole):
		_pole.queue_free()

	_ik = null
	_weapon = null


func _process(_delta: float) -> void:
	var weapon: Node3D = _weapon_in_two_hands()

	# A arma embainhada pela tecla é solta ainda em duas mãos, e nó solto se compara igual a null:
	# sem isto o IK seguiria a arma que já não existe.
	if weapon != _weapon or (is_instance_valid(_ik) and not is_instance_valid(_weapon)):
		attach(weapon)

	if not is_instance_valid(_ik):
		return

	_place_target()


## A arma na mão direita enquanto a pegada é de duas mãos; null fora disso.
func _weapon_in_two_hands() -> Node3D:
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands
	var attachments: Array[Node]

	if hands == null or not hands.is_two_handed():
		return null

	if is_instance_valid(_weapon) and not _weapon.get_parent().is_queued_for_deletion():
		return _weapon

	attachments = model.skeleton().get_children().filter(_holds_the_main_weapon)

	return null if attachments.is_empty() else attachments[0].get_child(0) as Node3D


static func _holds_the_main_weapon(node: Node) -> bool:
	var attachment: BoneAttachment3D = node as BoneAttachment3D

	return (
		attachment != null
		and attachment.bone_name == WeaponHands.MAIN_BONE
		and attachment.get_child_count() > 0
		and not attachment.is_queued_for_deletion()
	)


## O alvo do IK é o pulso: recua da segunda pegada o tanto que a palma fica à frente dele
## (WeaponHands.OFF_GRIP_OFFSET, no quadro da mão), para a palma cair no cabo.
func _place_target() -> void:
	var skeleton: Skeleton3D = model.skeleton()
	var hand: Basis = (
		(
			skeleton.global_transform
			* skeleton.get_bone_global_pose(skeleton.find_bone(ARM_BONES[2]))
		)
		. basis
	)
	var grip: Node3D = _weapon.find_child(OFF_GRIP_MARKER, true, false)

	_hilt.global_position = grip.global_position - hand * WeaponHands.OFF_GRIP_OFFSET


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
