class_name WeaponMount
extends RefCounted
## Prende o glb de uma arma num osso do corpo pelo marcador de pegada dela: na mão (hold) ou
## guardada na cintura e nas costas (stow). Usado pelo WeaponHands.


## Eixos da arma no quadro do corpo: +Y para `up` e +Z o mais perto de `face` em ângulo reto.
static func facing(up: Vector3, face: Vector3) -> Basis:
	var y: Vector3 = up.normalized()
	var z: Vector3 = (face - y * y.dot(face)).normalized()

	return Basis(y.cross(z), y, z)


## Guarda a arma no osso: a pegada a `offset` do osso e os eixos `basis`, ambos no quadro do corpo
## parado (o osso de descanso leva ao quadro dele; daí a arma segue o osso que a animação mexe).
static func stow(
	model: CharacterModel, weapon_name: String, bone: StringName, basis: Basis, offset: Vector3
) -> Node3D:
	var skeleton: Skeleton3D = model.skeleton()
	var rest: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	var to_body: Transform3D = model.global_transform.affine_inverse() * skeleton.global_transform
	var weapon: Node3D = hold(model, weapon_name, bone, Basis.IDENTITY, Vector3.ZERO)
	var grip: Vector3 = weapon.find_child(WeaponHands.GRIP_MARKER, true, false).position
	var at: Vector3 = to_body * rest.origin + offset

	weapon.transform = (
		rest.affine_inverse() * to_body.affine_inverse() * Transform3D(basis, at - basis * grip)
	)

	return weapon


## Prende a arma no osso pela pegada: o marcador de pegada cai no ponto da mão. Devolve a arma; o
## pai dela é o BoneAttachment3D criado no esqueleto.
static func hold(
	model: CharacterModel, weapon_name: String, bone: StringName, grip_basis: Basis, offset: Vector3
) -> Node3D:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var scene: PackedScene = load(WeaponHands.WEAPON_PATH % weapon_name)
	var weapon: Node3D = scene.instantiate()
	var grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)

	attachment.bone_name = bone
	model.skeleton().add_child(attachment)
	weapon.basis = grip_basis
	weapon.position = offset - weapon.basis * grip.position
	attachment.add_child(weapon)

	return weapon
