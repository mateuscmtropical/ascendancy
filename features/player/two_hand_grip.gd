class_name TwoHandGrip
extends Node
## A mão esquerda nas duas mãos quando a segunda pegada da arma não cai onde o clipe põe a mão.
## Os clipes melee/*_2H põem a palma esquerda CLIP_SPACING abaixo da direita, o lugar certo no cabo
## das espadas e também da clava, do machado e da maça (cabos longos com o grip_off ali). A adaga
## tem a segunda pegada (marcador grip_off do glb) noutro ponto do cabo, onde o clipe deixa a mão
## no ar. Nela o modificador LeftArmGrip (SkeletonModifier3D) resolve o braço esquerdo até o
## grip_off no mesmo quadro, alinhando a mão ao cabo e o cotovelo ao tronco; nas outras nada liga
## e o braço segue o clipe.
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

@export var player: Node3D
@export var model: CharacterModel

var _weapon: Node3D
var _modifier: LeftArmGrip
var _hands: WeaponHands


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


## Verdadeiro enquanto o modificador leva a mão esquerda (duas mãos numa arma que não é espada).
func is_correcting() -> bool:
	return is_instance_valid(_modifier) and _modifier.active


## Liga o braço esquerdo à segunda pegada da arma na mão; null ou uma espada desliga tudo.
func attach(weapon: Node3D) -> void:
	var off_grip: Node3D
	var skeleton: Skeleton3D

	detach()
	_weapon = weapon

	if weapon == null or not needs_correction(weapon):
		return

	off_grip = weapon.find_child(OFF_GRIP_MARKER, true, false) as Node3D
	skeleton = model.skeleton()
	_modifier = LeftArmGrip.new()
	_modifier.weapon = weapon
	_modifier.off_grip_local = _local_position_in(weapon, off_grip)
	_modifier.active = true
	skeleton.add_child(_modifier)
	_keep_last()


func detach() -> void:
	if is_instance_valid(_modifier):
		_modifier.active = false
		_modifier.queue_free()

	_modifier = null
	_weapon = null


func _process(_delta: float) -> void:
	var weapon: Node3D = _weapon_in_two_hands()

	# A arma embainhada pela tecla é solta ainda em duas mãos, e nó solto se compara igual a null:
	# sem isto o modificador seguiria a arma que já não existe.
	if weapon != _weapon or (is_instance_valid(_modifier) and not is_instance_valid(_weapon)):
		attach(weapon)

	if not is_instance_valid(_modifier):
		return

	_keep_last()


## A arma na mão direita enquanto a pegada é de duas mãos (fora da troca de saque/guarda); null
## fora disso.
func _weapon_in_two_hands() -> Node3D:
	if _hands == null:
		_hands = player.get_node_or_null(^"WeaponHands") as WeaponHands

	var attachments: Array[Node]

	if _hands == null or not _hands.is_two_handed() or _hands.is_switching():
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


## Mantém LeftArmGrip por último no esqueleto (depois de UpperBodyOverlay, BodyAccents e
## CastTension) para o braço esquerdo sempre ler a pose final de hand_r e spine_03.
func _keep_last() -> void:
	var parent: Node = _modifier.get_parent()

	if parent != null and _modifier.get_index() != parent.get_child_count() - 1:
		parent.move_child(_modifier, -1)


## Posição de `marker` no espaço local de `weapon`, mesmo que haja nós intermediários no glb.
static func _local_position_in(weapon: Node3D, marker: Node3D) -> Vector3:
	var point: Vector3 = Vector3.ZERO
	var cursor: Node3D = marker

	while cursor != null and cursor != weapon:
		point = cursor.transform * point
		cursor = cursor.get_parent() as Node3D

	return point
