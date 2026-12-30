extends Node
## SO NAS COPIAS DE FILMAGEM (render por CPU). O filtro anisotropico do lavapipe devolve NaN quando
## a malha nao tem UV (derivada zero): a peca sai preta e o brilho a cerca de branco. Material sem
## textura nenhuma nao precisa do filtro: passa ao trilinear comum, sem mudar a imagem.

func _enter_tree() -> void:
	get_tree().node_added.connect(_mend)


func _mend(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for surface in node.mesh.get_surface_count():
			_plain(node.mesh.surface_get_material(surface))
			_plain(node.get_surface_override_material(surface))
		_plain(node.material_override)


func _plain(material: Material) -> void:
	var look: BaseMaterial3D = material as BaseMaterial3D

	if look != null and look.albedo_texture == null and look.normal_texture == null:
		if look.roughness_texture == null and look.texture_filter == 5:
			look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
