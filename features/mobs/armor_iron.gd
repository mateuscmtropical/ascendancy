class_name ArmorIron
extends RefCounted
## O que uma armadura viva tem numa mão, para os efeitos dos golpes dela (ArmorStrikes): as malhas
## que acendem, e a base e a ponta de onde saem a estrela, a luz e as línguas de fogo. O escudo bate
## com a face, e o chute com a ponta do pé. Quem acende é a que vai bater: a adaga da esquerda, o
## escudo, e não sempre a arma da direita.

## Com que ela bate (a chave with do repertório, ArtBook) -> quais acendem, na ordem de all_of.
const MAIN: StringName = &"main"
const OFF: StringName = &"off"
const BOTH: StringName = &"both"
const FACE: StringName = &"face"
const FOOT: StringName = &"foot"
const IRONS: Dictionary[StringName, Array] = {
	MAIN: [0], OFF: [1], BOTH: [0, 1], FACE: [1], FOOT: [2]
}
const SHIELD_FACE: String = "face_center"
const KICKING_FOOT: String = "foot_r"
## Metade da largura do que solta fogo: um fio, e a face do escudo.
const THIN: float = 0.03
const WIDE: float = 0.2
const PALM: Vector3 = Vector3(0.0, 0.12, 0.0)
## O ferro do cajado começa aqui (parte do caminho da mão à cabeça dele).
const STAFF_FROM: float = 0.55

var parts: Array[MeshInstance3D] = []
var heat: float = 0.0
## O fogo que fica nela fora dos golpes: o do escudo erguido (ArmorWard).
var ward: float = 0.0
var width: float = THIN
## Tem fio (ou face): solta línguas e fagulhas.
var has_edge: bool = false
## Para onde a ponta ia da última vez que andou.
var swing: Vector3 = Vector3.ZERO

var _skeleton: Skeleton3D
var _bone: int
## A base e a ponta, no espaço do osso.
var _ends: Array[Vector3] = [Vector3.ZERO, PALM]
var _last_tip: Vector3 = Vector3.INF


## A mão direita, a esquerda e o pé que chuta.
static func all_of(model: LivingArmorModel) -> Array[ArmorIron]:
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var foot: ArmorIron = ArmorIron.new(skeleton, KICKING_FOOT)
	var ankle: Vector3 = skeleton.get_bone_global_rest(foot._bone).origin

	foot.has_edge = true
	foot._ends[1] = (
		skeleton.get_bone_global_rest(foot._bone).affine_inverse()
		* (ankle + Vector3(0.0, -ankle.y * 0.6, BlowRibbons.FOOT_REACH))
	)

	if model.role == ArmorTactics.MAGE:
		_mark_staff(skeleton)

	return [
		_in_hand(skeleton, WeaponHands.MAIN_BONE), _in_hand(skeleton, WeaponHands.OFF_BONE), foot
	]


func _init(skeleton: Skeleton3D, bone: StringName) -> void:
	_skeleton = skeleton
	_bone = skeleton.find_bone(bone)


## O calor dela: sobe até rising (0 a 1) e, sem subir, apaga fading por vez.
func burn(rising: float, fading: float, veil: ShaderMaterial) -> void:
	var shown: float

	heat = maxf(heat, rising) if rising > 0.0 else move_toward(heat, 0.0, fading)
	shown = maxf(heat, ward)

	for part in parts:
		part.material_overlay = veil if shown > 0.01 else null
		part.set_instance_shader_parameter(&"heat", shown)


## A base e a ponta no mundo, neste quadro: o suporte do osso só anda no fim dele.
func ends() -> Array[Vector3]:
	var hand: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(_bone)

	return [hand * _ends[0], hand * _ends[1]]


func watch(tip: Vector3) -> void:
	if _last_tip.is_finite() and _last_tip.distance_to(tip) > 0.02:
		swing = tip - _last_tip

	_last_tip = tip


static func _in_hand(skeleton: Skeleton3D, bone: StringName) -> ArmorIron:
	var iron: ArmorIron = ArmorIron.new(skeleton, bone)

	for holder: BoneAttachment3D in skeleton.find_children("*", "BoneAttachment3D", false, false):
		if holder.bone_name == bone:
			iron._hold(holder)

	return iron


func _hold(holder: BoneAttachment3D) -> void:
	var base: Node3D = holder.find_child(WeaponHands.BLADE_BASE_MARKER, true, false)
	var tip: Node3D = holder.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	var face: Node3D = holder.find_child(SHIELD_FACE, true, false)

	if face != null:
		base = holder.find_child(WeaponHands.GRIP_MARKER, true, false)
		tip = face
		width = WIDE

	parts.append_array(holder.find_children("*", "MeshInstance3D", true, false))

	if base != null and tip != null:
		has_edge = true
		_ends = [holder.to_local(base.global_position), holder.to_local(tip.global_position)]


## O cajado não traz as marcas de fio: sem elas a varrida dele não riscava o ar (BlowRibbons).
static func _mark_staff(skeleton: Skeleton3D) -> void:
	var held: BoneAttachment3D = BoneAttachment3D.new()

	held.bone_name = WeaponHands.MAIN_BONE
	skeleton.add_child(held)

	for mark: Array in [
		[WeaponHands.BLADE_BASE_MARKER, STAFF_FROM], [WeaponHands.BLADE_TIP_MARKER, 1.0]
	]:
		var pin: Node3D = Node3D.new()

		pin.name = mark[0]
		pin.position = WeaponHands.MAIN_GRIP_OFFSET.lerp(ArmorShotArts.ORB_LEAVES[1], mark[1])
		held.add_child(pin)
