class_name KnightArms
extends RefCounted
## As armas do Cavaleiro renegado (KnightModel): as duas adagas da primeira fase e a espada grande
## das outras. Todas ficam sempre no corpo: a que ele usa, nas mãos, e a outra guardada à vista (a
## espada nas costas, as adagas na cintura). Cada arma tem o rastro dela.

const DAGGERS: StringName = &"daggers"
const SWORD: StringName = &"sword"
## A espada nas costas e as adagas na cintura, no quadro do corpo (+X a esquerda, +Y para cima, +Z a
## frente): a pegada a partir do osso, para onde aponta a lâmina e para onde olha o chato dela.
## Provisório até as bainhas da arte; números do Claude.
const BACK_BONE: StringName = &"spine_03"
const BACK_GRIP: Vector3 = Vector3(-0.17, 0.26, -0.19)
const BACK_BLADE: Vector3 = Vector3(0.42, -0.9, -0.08)
const BACK_FACE: Vector3 = Vector3(0.0, 0.0, -1.0)
const HIP_BONE: StringName = &"pelvis"
const HIP_GRIP: Vector3 = Vector3(0.19, 0.06, 0.02)
const HIP_BLADE: Vector3 = Vector3(0.12, -0.85, -0.5)
const HIP_FACE: Vector3 = Vector3(1.0, 0.0, 0.0)

var in_hand: StringName = &""

var _skeleton: Skeleton3D
## Por arma, cada peça: o nó, onde fica na mão, onde fica guardada e o rastro.
var _pieces: Dictionary[StringName, Array] = {SWORD: [], DAGGERS: []}


func _init(skeleton: Skeleton3D, trails_in: Node3D, sword: Node3D, daggers: Array[Node3D]) -> void:
	_skeleton = skeleton
	_add(
		SWORD,
		sword,
		_in_right_hand(sword),
		_stowed(sword, BACK_BONE, BACK_GRIP, BACK_BLADE, BACK_FACE),
		trails_in
	)
	_add(
		DAGGERS,
		daggers[0],
		_in_right_hand(daggers[0]),
		_stowed(daggers[0], HIP_BONE, _right(HIP_GRIP), _right(HIP_BLADE), HIP_FACE),
		trails_in
	)
	_add(
		DAGGERS,
		daggers[1],
		_place(
			daggers[1],
			WeaponHands.OFF_BONE,
			WeaponHands.OFF_GRIP_BASIS,
			WeaponHands.OFF_GRIP_OFFSET
		),
		_stowed(daggers[1], HIP_BONE, HIP_GRIP, HIP_BLADE, HIP_FACE),
		trails_in
	)


## Põe a arma nas mãos e guarda a outra; vazio, guarda as duas.
func take(weapon: StringName) -> void:
	in_hand = weapon

	for kind in _pieces:
		_carry(kind, kind == weapon)


## A lâmina que está nas mãos risca o ar.
func cut(is_cutting: bool) -> void:
	for kind in _pieces:
		_cut_with(kind, is_cutting and kind == in_hand)


## As pontas das lâminas que estão nas mãos.
func tips() -> Array:
	return _pieces.get(in_hand, []).map(
		func(piece: Dictionary) -> Node3D:
			return piece["node"].find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	)


func _carry(kind: StringName, is_held: bool) -> void:
	for piece: Dictionary in _pieces[kind]:
		var place: Dictionary = piece["hand" if is_held else "stow"]
		var node: Node3D = piece["node"]

		if node.get_parent() != null:
			node.get_parent().remove_child(node)

		place["bone"].add_child(node)
		node.transform = place["at"]


func _cut_with(kind: StringName, is_cutting: bool) -> void:
	for piece: Dictionary in _pieces[kind]:
		var trail: BladeTrail = piece["trail"]

		if is_cutting:
			trail.start_cut()
		else:
			trail.stop_cut()


func _add(
	kind: StringName, node: Node3D, hand: Dictionary, stow: Dictionary, trails_in: Node3D
) -> void:
	var trail: BladeTrail = BladeTrail.new()

	_pieces[kind].append({"node": node, "hand": hand, "stow": stow, "trail": trail})
	trails_in.add_child(trail)
	trail.follow(
		node.find_child(WeaponHands.BLADE_BASE_MARKER, true, false),
		node.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	)


func _in_right_hand(weapon: Node3D) -> Dictionary:
	return _place(
		weapon, WeaponHands.MAIN_BONE, WeaponHands.MAIN_GRIP_BASIS, WeaponHands.MAIN_GRIP_OFFSET
	)


## Presa no osso pela pegada, com estes eixos e a pegada neste ponto do quadro do osso.
func _place(weapon: Node3D, bone: StringName, basis: Basis, at: Vector3) -> Dictionary:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)

	attachment.bone_name = bone
	_skeleton.add_child(attachment)

	return {"bone": attachment, "at": Transform3D(basis, at - basis * grip.position)}


## Guardada: a pegada a grip do osso, com a lâmina e o chato apontando no quadro do corpo.
func _stowed(
	weapon: Node3D, bone: StringName, grip: Vector3, blade: Vector3, face: Vector3
) -> Dictionary:
	var rest: Transform3D = _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))
	var up: Vector3 = blade.normalized()
	var out: Vector3 = (face - up * up.dot(face)).normalized()
	var to_bone: Transform3D = (
		Transform3D(rest.basis.orthonormalized(), rest.origin).affine_inverse()
	)

	return _place(
		weapon, bone, to_bone.basis * Basis(up.cross(out), up, out), to_bone * (rest.origin + grip)
	)


func _right(point: Vector3) -> Vector3:
	return Vector3(-point.x, point.y, point.z)
