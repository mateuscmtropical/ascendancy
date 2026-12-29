class_name WeaponMounts
extends RefCounted
## Onde a arma fica no corpo: na mão, presa ao osso pelo marcador de pegada do glb, ou guardada à
## vista (a espada pende na cintura, do lado esquerdo, de onde a mão direita saca; o broquel vai nas
## costas). WeaponHands decide o que vai aonde; aqui só se prende. No quadro do corpo (+X a
## esquerda, +Y para cima, +Z a frente): onde fica a pegada a partir do osso, para onde apontam a
## lâmina e o chato dela e para onde o broquel olha. A espada pende para trás e para fora, como a do
## Elden Ring: reta para baixo, a coxa do passo a atravessava. A pegada fica na cintura, à frente do
## quadril esquerdo: ao lado do quadril o braço direito (49 cm) não a alcançava (62 cm do ombro) sem
## atravessar a barriga.

const SHEATH_BONE: StringName = &"pelvis"
const SHEATH_GRIP_OFFSET: Vector3 = Vector3(0.17, 0.12, 0.18)
const SHEATH_BLADE_DIRECTION: Vector3 = Vector3(0.29, -0.42, -0.86)
const SHEATH_FLAT_DIRECTION: Vector3 = Vector3(1.0, 0.0, 0.0)
## The left hand's weapon hangs the same way at the right hip (P50).
const TO_RIGHT_HIP: Vector3 = Vector3(-1.0, 1.0, 1.0)
## the scabbard (scabbard): radii (m) at the mouth and at the point, the share of its width left
## across the flat, how far past the blade's point it reaches, its colours, and the metal band at
## the mouth
const SCABBARD_META: StringName = &"scabbard"
const SCABBARD_MARKERS: Dictionary[String, String] = {
	WeaponHands.GRIP_MARKER: "scabbard_hanger",
	WeaponHands.BLADE_BASE_MARKER: "scabbard_mouth",
	WeaponHands.BLADE_TIP_MARKER: "scabbard_point",
}
const SCABBARD_RADII: Vector2 = Vector2(0.034, 0.02)
const SCABBARD_FLAT: float = 0.45
const SCABBARD_TIP_ROOM: float = 0.03
const SCABBARD_LEATHER: Color = Color(0.3, 0.18, 0.1)
const SCABBARD_METAL: Color = Color(0.55, 0.5, 0.4)
const SCABBARD_BAND_RADII: Vector2 = Vector2(0.038, 0.037)
const SCABBARD_BAND_LENGTH: float = 0.035
## The middle of the back, not the upper chest: spine_03 leans more than the back in the fist guard
## and the buckler opened 13 cm at the bottom. The grip sinks in the clothes; the cape passes under
## the board.
const BACK_BONE: StringName = &"spine_02"
const BACK_GRIP_OFFSET: Vector3 = Vector3(0.0, 0.0, -0.122)
const BACK_FACE_DIRECTION: Vector3 = Vector3(0.0, 0.0, -1.0)
## Great swords too long and broad for the belt: slung across the back over the cape, the grip
## behind the right shoulder, the point low on the left; past the buckler when it hangs there too.
const BACK_WEAPONS: Array[String] = ["espada_renegada", "tidewake"]
## From the joint of the right shoulder, not from the back's bone: the shoulders of the two bodies
## are not equally wide, and the hand that comes over them has to find the grip on both.
const BACK_SWORD_FROM_SHOULDER: Vector3 = Vector3(-0.078, 0.122, -0.081)
const SHOULDER_BY_SIDE: Dictionary[Vector3, StringName] = {
	Vector3.ONE: &"upperarm_r", TO_RIGHT_HIP: &"upperarm_l"
}
const BACK_SWORD_DIRECTION: Vector3 = Vector3(0.62, -0.78, -0.03)
## The face the fist has outward when it comes over the shoulder: the blade is the same on both.
const BACK_SWORD_FACE: Vector3 = Vector3(0.0, 0.0, 1.0)
const BACK_SWORD_OVER_SHIELD: float = 0.09
## Skeleton meta: how far (m) the worn cape stands off the body, set by PlayerOutfit; the slung
## buckler moves back as much, so it lies on the cape and not in it.
const BACK_ROOM_META: StringName = &"back_room"

const OFFSET_BY_BONE: Dictionary[StringName, Vector3] = {
	WeaponHands.MAIN_BONE: WeaponHands.MAIN_GRIP_OFFSET,
	WeaponHands.OFF_BONE: WeaponHands.OFF_GRIP_OFFSET,
}

static var _weapon_scenes: Dictionary[String, PackedScene] = {}


## A arma na mão (pela pegada) ou guardada por `stow`; o pai dela é o osso. Nula se não há arma.
static func mount(
	model: CharacterModel,
	weapon_name: String,
	is_in_hand: bool,
	stow: Callable,
	bone: StringName,
	grip_basis: Basis
) -> Node3D:
	var attachment: BoneAttachment3D

	if weapon_name == "":
		return null

	attachment = (
		hold(model, weapon_name, bone, grip_basis, OFFSET_BY_BONE[bone])
		if is_in_hand
		else stow.call(model, weapon_name)
	)

	return weapon_of(attachment)


## Prende a arma no osso pela pegada: o marcador de pegada cai no ponto da mão.
static func hold(
	model: CharacterModel, weapon_name: String, bone: StringName, grip_basis: Basis, offset: Vector3
) -> BoneAttachment3D:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var weapon: Node3D = _weapon_scene(weapon_name).instantiate()
	var grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)

	attachment.bone_name = bone
	model.skeleton().add_child(attachment)
	weapon.basis = grip_basis
	weapon.position = offset - weapon.basis * grip.position
	attachment.add_child(weapon)

	return attachment


static func _weapon_scene(weapon_name: String) -> PackedScene:
	var cached: PackedScene = _weapon_scenes.get(weapon_name)

	if cached != null:
		return cached

	var loaded: PackedScene = load(WeaponHands.WEAPON_PATH % weapon_name) as PackedScene

	_weapon_scenes[weapon_name] = loaded

	return loaded


## A espada na bainha, na cintura; a grande, nas costas.
static func sheathe(model: CharacterModel, weapon_name: String) -> BoneAttachment3D:
	return _sheathe_at(model, weapon_name, Vector3.ONE)


static func sheathe_right(model: CharacterModel, weapon_name: String) -> BoneAttachment3D:
	return _sheathe_at(model, weapon_name, TO_RIGHT_HIP)


static func _sheathe_at(
	model: CharacterModel, weapon_name: String, side: Vector3
) -> BoneAttachment3D:
	if BACK_WEAPONS.has(weapon_name):
		return _sling_sword(model, weapon_name, side)

	return _stow(
		model,
		weapon_name,
		SHEATH_BONE,
		_facing(SHEATH_BLADE_DIRECTION * side, SHEATH_FLAT_DIRECTION * side),
		SHEATH_GRIP_OFFSET * side
	)


## The empty scabbard on the belt where the sword hangs sheathed: it stays there with the sword out,
## so the blade is seen leaving and entering it, and it covers the sheathed blade (blind review of
## 2026-12-13: the sheathed sword read as a loose blade sticking out of the body, with no scabbard).
## Built round the weapon's own blade markers: a dark leather sleeve, flat across the edge,
## narrowing to the point, with a metal band at the mouth.
static func scabbard(
	model: CharacterModel, weapon_name: String, is_right_hip: bool = false
) -> BoneAttachment3D:
	var side: Vector3 = TO_RIGHT_HIP if is_right_hip else Vector3.ONE
	var attachment: BoneAttachment3D = _sheathe_at(model, weapon_name, side)
	var holder: Node3D = weapon_of(attachment)
	var base: Vector3 = (
		(holder.find_child(WeaponHands.BLADE_BASE_MARKER, true, false) as Node3D).position
	)
	var tip: Vector3 = (
		(holder.find_child(WeaponHands.BLADE_TIP_MARKER, true, false) as Node3D).position
	)
	var width_axis: Vector3 = _width_axis(holder)
	var length: float = base.distance_to(tip) + SCABBARD_TIP_ROOM
	var along: Basis = Basis(
		width_axis, (tip - base).normalized(), width_axis.cross((tip - base).normalized())
	)

	holder.set_meta(SCABBARD_META, true)

	# the weapon's markers become the scabbard's: nothing takes it for a weapon (the trail, the
	# hand-over)
	for marker in SCABBARD_MARKERS:
		holder.find_child(marker, true, false).name = SCABBARD_MARKERS[marker]

	for mesh in holder.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).visible = false

	var centre: Vector3 = base.lerp(tip, 0.5) + along.y * SCABBARD_TIP_ROOM * 0.5

	holder.add_child(_scabbard_part(SCABBARD_RADII, length, SCABBARD_LEATHER, along, centre))
	holder.add_child(
		_scabbard_part(
			SCABBARD_BAND_RADII,
			SCABBARD_BAND_LENGTH,
			SCABBARD_METAL,
			along,
			base + along.y * SCABBARD_BAND_LENGTH * 0.5
		)
	)

	return attachment


## The weapon's crossguard runs across the edge: of its frame's X and Z, the one the meshes reach
## furthest along.
static func _width_axis(weapon: Node3D) -> Vector3:
	var reach: Vector3 = Vector3.ZERO

	for mesh in weapon.find_children("*", "MeshInstance3D", true, false):
		reach = reach.max((mesh as MeshInstance3D).get_aabb().size)

	return Vector3.RIGHT if reach.x >= reach.z else Vector3.BACK


## A tapered sleeve (`radii`: at the mouth, at the point) of `length` along `along.y`, centred on
## `centre`, flattened across `along.z` to SCABBARD_FLAT of its width.
static func _scabbard_part(
	radii: Vector2, length: float, colour: Color, along: Basis, centre: Vector3
) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	var shape: CylinderMesh = CylinderMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()

	# the cylinder's top is its +Y, here toward the point
	shape.top_radius = radii.y
	shape.bottom_radius = radii.x
	shape.height = length
	shape.radial_segments = 12
	shape.rings = 1
	material.albedo_color = colour
	material.roughness = 0.75 if colour == SCABBARD_LEATHER else 0.35
	material.metallic = 0.0 if colour == SCABBARD_LEATHER else 0.8
	shape.material = material
	part.mesh = shape
	part.transform = Transform3D(along * Basis.from_scale(Vector3(1.0, 1.0, SCABBARD_FLAT)), centre)

	return part


## O escudo nas costas.
static func sling(model: CharacterModel, weapon_name: String) -> BoneAttachment3D:
	var room: float = model.skeleton().get_meta(BACK_ROOM_META, 0.0)

	return _stow(
		model,
		weapon_name,
		BACK_BONE,
		_facing(Vector3.UP, BACK_FACE_DIRECTION),
		BACK_GRIP_OFFSET + BACK_FACE_DIRECTION * room
	)


## A espada grande atravessada nas costas, por fora da capa e do escudo; a da mão esquerda, cruzada
## com a outra.
static func _sling_sword(
	model: CharacterModel, weapon_name: String, side: Vector3
) -> BoneAttachment3D:
	var skeleton: Skeleton3D = model.skeleton()
	var to_shoulder: Vector3 = _between(model, BACK_BONE, SHOULDER_BY_SIDE[side])
	var has_shield: bool = skeleton.get_children().any(
		func(child: Node) -> bool:
			return (
				child is BoneAttachment3D
				and child.bone_name == BACK_BONE
				and child.get_child_count() > 0
				and not child.is_queued_for_deletion()
			)
	)

	return _stow(
		model,
		weapon_name,
		BACK_BONE,
		_facing(BACK_SWORD_DIRECTION * side, BACK_SWORD_FACE),
		(
			to_shoulder
			+ BACK_SWORD_FROM_SHOULDER * side
			+ BACK_FACE_DIRECTION * back_room(skeleton, has_shield)
		)
	)


## How far (m) a sword slung there stands off the body: over the worn cape and over the buckler.
static func back_room(skeleton: Skeleton3D, is_over_shield: bool) -> float:
	var cape: float = skeleton.get_meta(BACK_ROOM_META, 0.0)

	return cape + (BACK_SWORD_OVER_SHIELD if is_over_shield else 0.0)


## From one bone to another in the body's frame, both at rest.
static func _between(model: CharacterModel, from: StringName, to: StringName) -> Vector3:
	var skeleton: Skeleton3D = model.skeleton()
	var to_body: Basis = (model.global_transform.affine_inverse() * skeleton.global_transform).basis
	var places: Array = [from, to].map(
		func(bone: StringName) -> Vector3:
			return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	)

	return to_body * (places[1] - places[0])


## A arma presa no anexo.
static func weapon_of(attachment: BoneAttachment3D) -> Node3D:
	return attachment.get_child(0) as Node3D


## Guarda a arma no osso: a pegada a `offset` do osso e os eixos `basis`, ambos no quadro do corpo
## parado (o osso de descanso leva ao quadro dele; daí a arma segue o osso que a animação mexe).
static func _stow(
	model: CharacterModel, weapon_name: String, bone: StringName, basis: Basis, offset: Vector3
) -> BoneAttachment3D:
	var skeleton: Skeleton3D = model.skeleton()
	var rest: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	var to_body: Transform3D = model.global_transform.affine_inverse() * skeleton.global_transform
	var attachment: BoneAttachment3D = hold(model, weapon_name, bone, Basis.IDENTITY, Vector3.ZERO)
	var weapon: Node3D = weapon_of(attachment)
	var grip: Vector3 = weapon.find_child(WeaponHands.GRIP_MARKER, true, false).position
	var at: Vector3 = to_body * rest.origin + offset

	weapon.transform = (
		rest.affine_inverse() * to_body.affine_inverse() * Transform3D(basis, at - basis * grip)
	)

	return attachment


## Eixos da arma no quadro do corpo: +Y para `up` e +Z o mais perto de `face` em ângulo reto.
static func _facing(up: Vector3, face: Vector3) -> Basis:
	var y: Vector3 = up.normalized()
	var z: Vector3 = (face - y * y.dot(face)).normalized()

	return Basis(y.cross(z), y, z)
