extends SceneTree
## Lista os nomes dos materiais de cada superfície dos modelos glTF de árvores e arbustos do mundo
## gerado e mostra quais são mapeados para o shader pictórico (WildsFoliage).
## Uso: tools/Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tools_src/list_foliage_materials.gd

const INSPECTED_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.FLOWER_BUSH,
	WildsFlora.Kind.BERRY_BUSH,
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BROADLEAF_TALL,
	WildsFlora.Kind.BROADLEAF_SLIM,
	WildsFlora.Kind.BROADLEAF_FULL,
	WildsFlora.Kind.BROADLEAF_WIDE,
	WildsFlora.Kind.APPLE_TREE,
	WildsFlora.Kind.ORANGE_TREE,
	WildsFlora.Kind.OLD_TREE_WIDE,
	WildsFlora.Kind.OLD_TREE_TALL,
	WildsFlora.Kind.BLOOM_TREE,
	WildsFlora.Kind.TIER_TREE_WIDE,
	WildsFlora.Kind.TIER_TREE_BENT,
	WildsFlora.Kind.PINE_FULL,
	WildsFlora.Kind.PINE_MEDIUM,
	WildsFlora.Kind.PINE_SLIM,
	WildsFlora.Kind.PALM,
]


func _initialize() -> void:
	for kind: WildsFlora.Kind in INSPECTED_KINDS:
		_inspect_kind(kind)

	quit(0)


func _inspect_kind(kind: WildsFlora.Kind) -> void:
	var kind_name: String = WildsFlora.Kind.keys()[kind]
	var path: String = WildsChunkContent.MODEL_BY_KIND[kind]
	var scene: PackedScene = load(path)
	var instance: Node = scene.instantiate()
	var mesh_nodes: Array[Node] = instance.find_children("*", "MeshInstance3D", true, false)

	for node: Node in mesh_nodes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D

		if mesh_instance == null or mesh_instance.mesh == null:
			continue

		_print_mesh_surfaces(kind_name, path, mesh_instance)

	instance.free()


func _print_mesh_surfaces(kind_name: String, path: String, mesh_instance: MeshInstance3D) -> void:
	var mesh: Mesh = mesh_instance.mesh
	var surface_count: int = mesh.get_surface_count()

	for surface in surface_count:
		var material: Material = mesh.surface_get_material(surface)
		var mat_name: String = material.resource_name if material != null else "<null>"
		var tag: String = "LEAF" if WildsFoliage.is_leaf_material(mat_name) else "KEEP"

		print(
			(
				"%s | %s | mesh=%s | surface=%d | material=%s | %s"
				% [kind_name, path, mesh_instance.name, surface, mat_name, tag]
			)
		)
