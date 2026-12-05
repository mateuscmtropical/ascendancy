extends GutTest
## Testes do mapeamento de folhagem pictorica (features/wilds/wilds_foliage.gd): toda arvore e
## arbusto recebe o shader nas superficies de folha e nunca em troncos, cascas, frutas ou flores.

const BUSH_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.FLOWER_BUSH,
	WildsFlora.Kind.BERRY_BUSH,
]
const NON_FOLIAGE_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.ROCK,
	WildsFlora.Kind.PEBBLE,
	WildsFlora.Kind.SPIRE_TALL,
	WildsFlora.Kind.SPIRE_TWIN,
	WildsFlora.Kind.SPIRE_STUB,
]


func test_every_tree_and_bush_gets_foliage_shader_on_leaves_and_never_on_trunks() -> void:
	var all_kinds: Array[WildsFlora.Kind] = []

	all_kinds.append_array(WildsImpostors.TREE_KINDS)
	all_kinds.append_array(BUSH_KINDS)

	for kind: WildsFlora.Kind in all_kinds:
		var audit: Dictionary = _audit_kind_materials(kind)
		var kind_name: String = WildsFlora.Kind.keys()[kind]

		assert_gt(audit["leaf_mapped"], 0, "%s tem ao menos uma superficie de folha" % kind_name)
		assert_eq(audit["leaf_missed"], 0, "%s mapeou todas as superficies de folha" % kind_name)
		assert_eq(
			audit["non_leaf_corrupted"],
			0,
			"%s nao alterou tronco, casca, fruta ou flor" % kind_name
		)
		assert_eq(audit["bad_params"], 0, "%s recebeu limites de copa e alfa validos" % kind_name)


func test_bush_common_uses_green_leaf_texture_with_foliage_shader() -> void:
	var meshes: Array = WildsChunkContent.meshes_of(WildsFlora.Kind.BUSH)
	var first_mesh: Mesh = meshes[0]
	var material: ShaderMaterial = first_mesh.surface_get_material(0) as ShaderMaterial
	var texture: Texture2D

	assert_not_null(material, "moita comum usa ShaderMaterial de folhagem")
	assert_eq(material.shader, WildsFoliage.FOLIAGE_SHADER)
	texture = material.get_shader_parameter(&"albedo_texture")
	assert_eq(texture, WildsFoliage.GREEN_BUSH_TEXTURE, "moita comum usa folha verde")


func test_rocks_and_spires_do_not_get_foliage_shader() -> void:
	var foliage_surfaces: int = 0

	for kind: WildsFlora.Kind in NON_FOLIAGE_KINDS:
		var meshes: Array = WildsChunkContent.meshes_of(kind)

		foliage_surfaces += _count_foliage_surfaces(meshes)

	assert_eq(foliage_surfaces, 0, "pedras e pinaculos nao recebem shader de folhagem")


func test_frozen_wind_zeroes_wind_strength_for_impostor_baking() -> void:
	var path: String = WildsChunkContent.MODEL_BY_KIND[WildsFlora.Kind.BROADLEAF_ROUND]
	var scene: PackedScene = load(path)
	var tree_node: Node3D = scene.instantiate() as Node3D
	var mesh_nodes: Array[Node]
	var bark_material: Material
	var leaf_material: ShaderMaterial
	var wind_strength: float
	var bark_is_foliage: bool

	WildsFoliage.apply_to_node(tree_node, true)
	mesh_nodes = tree_node.find_children("*", "MeshInstance3D", true, false)
	bark_material = (mesh_nodes[0] as MeshInstance3D).mesh.surface_get_material(0)
	leaf_material = (mesh_nodes[0] as MeshInstance3D).mesh.surface_get_material(1) as ShaderMaterial
	wind_strength = float(leaf_material.get_shader_parameter(&"wind_strength"))
	bark_is_foliage = WildsFoliage.is_foliage_material(bark_material)
	tree_node.free()

	assert_false(bark_is_foliage, "tronco fica intocado no bake")
	assert_not_null(leaf_material)
	assert_eq(leaf_material.shader, WildsFoliage.FOLIAGE_SHADER)
	assert_almost_eq(wind_strength, 0.0, 0.0001, "vento congelado no bake dos impostores")


func _audit_kind_materials(kind: WildsFlora.Kind) -> Dictionary:
	var path: String = WildsChunkContent.MODEL_BY_KIND[kind]
	var scene: PackedScene = load(path)
	var raw_instance: Node = scene.instantiate()
	var raw_nodes: Array[Node] = raw_instance.find_children("*", "MeshInstance3D", true, false)
	var processed_meshes: Array = WildsChunkContent.meshes_of(kind)
	var counts: Dictionary = {
		"leaf_mapped": 0,
		"leaf_missed": 0,
		"non_leaf_corrupted": 0,
		"bad_params": 0,
	}
	var actual_count: int = processed_meshes.size()
	var expected_count: int = raw_nodes.size()

	assert_eq(actual_count, expected_count)

	for mesh_index in processed_meshes.size():
		var raw_mesh: Mesh = (raw_nodes[mesh_index] as MeshInstance3D).mesh
		var processed_mesh: Mesh = processed_meshes[mesh_index]

		_audit_mesh_surfaces(raw_mesh, processed_mesh, counts)

	raw_instance.free()

	return counts


func _audit_mesh_surfaces(raw_mesh: Mesh, processed_mesh: Mesh, counts: Dictionary) -> void:
	var surface_count: int = raw_mesh.get_surface_count()

	for surface in surface_count:
		var raw_mat: Material = raw_mesh.surface_get_material(surface)
		var out_mat: Material = processed_mesh.surface_get_material(surface)
		var raw_name: String = raw_mat.resource_name if raw_mat != null else ""
		var expects_leaf: bool = WildsFoliage.is_leaf_material(raw_name)
		var is_foliage: bool = WildsFoliage.is_foliage_material(out_mat)

		if expects_leaf and is_foliage:
			var is_valid: bool = _has_valid_foliage_params(raw_name, out_mat)

			counts["leaf_mapped"] += 1
			counts["bad_params"] += int(not is_valid)
		elif expects_leaf:
			counts["leaf_missed"] += 1
		elif is_foliage:
			counts["non_leaf_corrupted"] += 1


func _has_valid_foliage_params(raw_name: String, material: Material) -> bool:
	var shader_mat: ShaderMaterial = material as ShaderMaterial
	var min_y: float = float(shader_mat.get_shader_parameter(&"canopy_min_y"))
	var max_y: float = float(shader_mat.get_shader_parameter(&"canopy_max_y"))
	var use_alpha: bool = bool(shader_mat.get_shader_parameter(&"use_alpha_scissor"))
	var alpha_cut: float = float(shader_mat.get_shader_parameter(&"alpha_cut"))
	var expects_alpha: bool = raw_name != "M_OldLeaf"

	if max_y <= min_y:
		return false

	if use_alpha != expects_alpha:
		return false

	# Escrever ALPHA no miolo maciço, mesmo 1, fazia a placa pintar o que ele mesmo escondia.
	if (shader_mat.shader == WildsFoliage.SOLID_SHADER) == use_alpha:
		return false

	if expects_alpha and alpha_cut <= 0.0:
		return false

	return true


func _count_foliage_surfaces(meshes: Array) -> int:
	var total: int = 0

	for mesh: Mesh in meshes:
		total += _count_mesh_foliage_surfaces(mesh)

	return total


func _count_mesh_foliage_surfaces(mesh: Mesh) -> int:
	var total: int = 0
	var surface_count: int = mesh.get_surface_count()

	for surface in surface_count:
		var material: Material = mesh.surface_get_material(surface)

		if WildsFoliage.is_foliage_material(material):
			total += 1

	return total
