@tool
extends EditorScenePostImport
## Script de import do que é do cavaleiro renegado (a espada, o corpo do chefe e as peças do set):
## troca os materiais que vêm do Blender pelos do jogo (o azul vira poder que corre) e pendura de
## onde o poder se solta: a energia na lâmina (BladeEnergy) e fiapos (PowerWisps) na viseira e nas
## ombreiras, filhos da malha, para irem com ela a quem a vestir.

## O material que vem do Blender -> o do jogo: o poder que corre, o pano que escurece do corpo
## para a barra e o penacho, que é poder vermelho no formato da crina.
const MATERIALS: Dictionary[String, Material] = {
	"M_KnightPower": preload("res://art/vfx/knight_power.tres"),
	"M_KnightCloth": preload("res://art/vfx/knight_cloth.tres"),
	"M_KnightCrest": preload("res://art/vfx/knight_crest.tres"),
}
const BLADE_ENERGY: PackedScene = preload("res://features/combat/blade_energy.tscn")
## Por caminho: no --import headless a classe nova ainda não está no cache de class_name.
const WISPS: GDScript = preload("res://features/combat/power_wisps.gd")
const BLADE_MARKER: String = "blade_tip"
## As línguas da BladeEnergy são do tamanho da espada; as das adagas são de KnightArms.
const SMALL_BLADE: String = "adaga"
## Pedaço do nome do arquivo -> ossos de onde saem fiapos. O corpo do chefe tem todos.
const BONES_BY_PIECE: Dictionary[String, Array] = {
	"elmo_cavaleiro": ["Head"],
	"peitoral_cavaleiro": ["clavicle_l", "clavicle_r"],
	"forsworn_knight": ["Head", "clavicle_l", "clavicle_r"],
}
## Raiz e rumo (com o tamanho) dos fiapos, em metros a partir da cabeça do osso, no lado esquerdo;
## o direito é o espelho. Na cabeça saem da ponta da viseira; no ombro, do alto da ombreira.
const HEAD_WISPS: Array[Array] = [
	[Vector3(0.074, 0.112, 0.040), Vector3(0.150, 0.060, -0.050)],
	[Vector3(0.076, 0.118, 0.028), Vector3(0.170, 0.115, -0.090)],
	[Vector3(0.077, 0.114, 0.012), Vector3(0.110, 0.150, -0.110)],
	[Vector3(0.062, 0.100, 0.066), Vector3(0.090, 0.090, 0.015)],
]
const SHOULDER_WISPS: Array[Array] = [
	[Vector3(0.150, 0.110, 0.030), Vector3(0.030, 0.150, 0.000)],
	[Vector3(0.215, 0.085, -0.020), Vector3(0.070, 0.140, -0.030)],
	[Vector3(0.255, 0.040, 0.020), Vector3(0.110, 0.090, 0.000)],
	[Vector3(0.190, 0.095, -0.080), Vector3(0.040, 0.130, -0.060)],
	[Vector3(0.110, 0.115, -0.050), Vector3(-0.020, 0.120, -0.030)],
]


func _post_import(scene: Node) -> Object:
	var meshes: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)

	for body: MeshInstance3D in meshes:
		_dye(body.mesh)

	if (
		scene.find_child(BLADE_MARKER, true, false) != null
		and not get_source_file().contains(SMALL_BLADE)
	):
		_hang(BLADE_ENERGY.instantiate(), scene, scene)

	for piece in BONES_BY_PIECE:
		if get_source_file().contains(piece):
			for bone: String in BONES_BY_PIECE[piece]:
				_hang(_wisps_at(bone, meshes[0].get_parent()), meshes[0], scene)

	return scene


func _dye(body: Mesh) -> void:
	for surface in body.get_surface_count():
		var material_name: String = body.surface_get_material(surface).resource_name

		if MATERIALS.has(material_name):
			body.surface_set_material(surface, MATERIALS[material_name])


func _wisps_at(bone: String, skeleton: Skeleton3D) -> MeshInstance3D:
	var wisps: MeshInstance3D = WISPS.new()
	var origin: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	var roots: Array[Array] = []
	var side: Vector3 = Vector3(-1.0 if bone.ends_with("_r") else 1.0, 1.0, 1.0)
	var mirrored: Array = [side]
	var spots: Array[Array] = SHOULDER_WISPS

	if bone == "Head":
		mirrored = [side, Vector3(-1.0, 1.0, 1.0)]
		spots = HEAD_WISPS

	for mirror: Vector3 in mirrored:
		for spot in spots:
			roots.append([origin + spot[0] * mirror, spot[1] * mirror])

	wisps.name = "Wisps_%s" % bone
	wisps.bone_name = bone
	wisps.mesh = WISPS.build(roots, hash(bone))
	wisps.custom_aabb = wisps.mesh.get_aabb().grow(WISPS.REACH)

	return wisps


func _hang(node: Node, parent: Node, scene: Node) -> void:
	parent.add_child(node)
	node.owner = scene
