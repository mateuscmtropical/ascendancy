class_name BossTrappings
extends RefCounted
## O que o chefe veste por cima do corpo da espécie, para não parecer só um bicho maior: a coroa e
## o cutelo do rei goblin, o capacete de mina do capataz, o gelo do alfa, as placas do javali, o que
## o slime engoliu (art/bosses/trappings_<nome>.glb, de tools_src/build_boss_trappings.py). Cada
## peça chama "<osso>__<peça>", foi feita no lugar com o corpo em repouso, e fica presa ao osso.

const BONE_SEPARATOR: String = "__"
## O que sai do corpo do goblin: a cimitarra (um segmento com raio) e o escudo (um disco) fazem uma
## malha só com ele (build_goblin.CONFIG, "rigid"), e duas armas na mesma mão não dá.
## A ponta vai além da lâmina: com o segmento justo sobravam cacos na mão (foto de 20/12).
const GOBLIN_BLADE: PackedVector3Array = [Vector3(-0.465, 0.56, 0.18), Vector3(-0.22, 0.77, 0.76)]
const BLADE_RADIUS: float = 0.12
const SHIELD_CENTER: Vector3 = Vector3(0.2, 0.64, 0.39)
const SHIELD_WAY: Vector3 = Vector3(0.411, 0.0, 0.911)
const SHIELD_SIZE: Vector2 = Vector2(0.29, 0.085)
## Ossos por vértice na pele do goblin.
const SLOTS: int = 4
## Acende assim na segunda fase.
const KINDLED_GLOW: float = 5.0
## Uma luz pálida (o gelo do lobo, saturação abaixo de PALE) sobe para uma cor viva e a peça
## escurece: só mais forte, ela virava um recorte branco, sem face nenhuma.
const PALE: float = 0.5
const KINDLED_SATURATION: float = 0.72
const KINDLED_SHADE: float = 0.55


## Veste model e devolve as peças.
static func dress(model: Node3D, trappings: PackedScene) -> Array[MeshInstance3D]:
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var worn: Node3D = trappings.instantiate()
	var pieces: Array[MeshInstance3D] = []

	pieces.assign(worn.find_children("*" + BONE_SEPARATOR + "*", "MeshInstance3D", true, false))

	for piece in pieces:
		_hang(piece, skeleton, _transform_inside(skeleton, model))

	worn.free()

	return pieces


## Tira da malha do goblin a cimitarra com o punho e, se takes_shield, o escudo com a mão dele. O
## queixo encosta no escudo: cada parte sai só dos ossos do braço dela. As mãos são do GoblinHands.
static func disarm(model: Node3D, takes_shield: bool) -> void:
	var skin: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept: PackedInt32Array = PackedInt32Array()
	var bare: ArrayMesh = ArrayMesh.new()
	var lost: Array[bool] = []

	for vertex in points.size():
		var bone: StringName = main_bone(skin.skin, arrays, vertex)
		var is_lost: bool = GoblinHands.is_past_wrist(points[vertex], bone, takes_shield)

		if bone == &"forearm.R":
			is_lost = is_lost or _is_blade(points[vertex])
		elif bone == &"forearm.L" and takes_shield:
			is_lost = is_lost or _is_shield(points[vertex])

		lost.append(is_lost)

	for corner in range(0, indices.size(), 3):
		if not range(3).any(func(side: int) -> bool: return lost[indices[corner + side]]):
			kept.append_array(indices.slice(corner, corner + 3))

	arrays[Mesh.ARRAY_INDEX] = kept
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	bare.surface_set_material(0, skin.mesh.surface_get_material(0))
	skin.mesh = bare


## O osso que mais segura o vértice.
static func main_bone(skin: Skin, arrays: Array, vertex: int) -> StringName:
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var most: int = vertex * SLOTS

	for slot in SLOTS:
		if weights[vertex * SLOTS + slot] > weights[most]:
			most = vertex * SLOTS + slot

	return skin.get_bind_name((arrays[Mesh.ARRAY_BONES] as PackedInt32Array)[most])


## Segunda fase: o que brilha nas peças brilha mais.
static func kindle(pieces: Array[MeshInstance3D]) -> void:
	for piece in pieces:
		_kindle_piece(piece)


static func _kindle_piece(piece: MeshInstance3D) -> void:
	for surface in piece.mesh.get_surface_count():
		var material: StandardMaterial3D = piece.get_active_material(surface) as StandardMaterial3D

		if material != null and material.emission_enabled:
			material = material.duplicate()
			material.emission_energy_multiplier *= KINDLED_GLOW

			if material.emission.s < PALE:
				material.emission.s = KINDLED_SATURATION
				material.albedo_color = material.albedo_color.darkened(1.0 - KINDLED_SHADE)

			piece.set_surface_override_material(surface, material)


## O osso da peça: o nome de nó troca o ponto de "arm.L" por "_", o do osso não.
static func bone_of(piece: Node) -> String:
	var bone: String = String(piece.name).get_slice(BONE_SEPARATOR, 0)
	var side: String = bone.right(2)

	return bone.trim_suffix(side) + side.replace("_", ".") if side in ["_L", "_R"] else bone


static func _hang(piece: MeshInstance3D, skeleton: Skeleton3D, inside: Transform3D) -> void:
	var attachment: BoneAttachment3D
	var bone: String = bone_of(piece)
	var rest: Transform3D

	if piece.name == &"chest__cape":
		piece.owner = null
		piece.reparent(skeleton, false)
		CapeDrape.fit_king(piece, skeleton)
		return

	# Sem osso desse nome (a ponta da arma, BossOutfit): fica no esqueleto até achar onde ir.
	if skeleton.find_bone(bone) < 0:
		piece.owner = null
		piece.reparent(skeleton, false)

		return

	rest = inside * skeleton.get_bone_global_rest(skeleton.find_bone(bone))

	attachment = BoneAttachment3D.new()
	attachment.bone_name = bone
	skeleton.add_child(attachment)
	piece.owner = null
	piece.reparent(attachment, false)
	piece.transform = rest.affine_inverse() * piece.transform


## Onde node está dentro de root, sem precisar da árvore.
static func _transform_inside(node: Node3D, root: Node3D) -> Transform3D:
	var place: Transform3D = node.transform
	var above: Node = node.get_parent()

	while above != root:
		place = (above as Node3D).transform * place
		above = above.get_parent()

	return place


static func _is_blade(point: Vector3) -> bool:
	var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
		point, GOBLIN_BLADE[0], GOBLIN_BLADE[1]
	)

	return point.distance_to(nearest) < BLADE_RADIUS


static func _is_shield(point: Vector3) -> bool:
	var away: Vector3 = point - SHIELD_CENTER
	var along: float = away.dot(SHIELD_WAY)

	return absf(along) < SHIELD_SIZE.y and (away - SHIELD_WAY * along).length() < SHIELD_SIZE.x
