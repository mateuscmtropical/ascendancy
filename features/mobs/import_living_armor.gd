@tool
extends EditorScenePostImport
## O importador glTF 4.7 duplica uma imagem embutida a cada material que a usa.
## Unifica só os mapas nativos idênticos da nova casca, sem misturar cor, normal e dados lineares.
## Roda apenas no import das três variantes; não tem trabalho no executável nem no guerreiro.

const MAP_KIND: Dictionary[StringName, StringName] = {
	&"albedo_texture": &"color",
	&"emission_texture": &"color",
	&"normal_texture": &"normal",
	&"metallic_texture": &"linear",
	&"roughness_texture": &"linear",
	&"ao_texture": &"linear",
}


func _post_import(scene: Node) -> Object:
	var shared: Dictionary[String, Texture2D] = {}
	var keys: Dictionary[int, String] = {}

	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.skin == null:
			continue

		for i: int in part.mesh.get_surface_count():
			var look: StandardMaterial3D = part.mesh.surface_get_material(i) as StandardMaterial3D

			if look != null:
				_share_maps(look, shared, keys)

	return scene


static func _share_maps(
	look: StandardMaterial3D, shared: Dictionary[String, Texture2D], keys: Dictionary[int, String]
) -> void:
	for slot: StringName in MAP_KIND:
		var tex: Texture2D = look.get(slot)

		if not tex is PortableCompressedTexture2D:
			continue

		var id: int = tex.get_instance_id()

		if not keys.has(id):
			keys[id] = _image_key(tex)

		if keys[id].is_empty():
			continue

		var key: String = "%s:%s" % [MAP_KIND[slot], keys[id]]

		if shared.has(key):
			look.set(slot, shared[key])
		else:
			shared[key] = tex


static func _image_key(tex: PortableCompressedTexture2D) -> String:
	var image: Image = tex.get_image()

	if image == null or image.is_empty():
		return ""

	var digest: HashingContext = HashingContext.new()

	digest.start(HashingContext.HASH_SHA256)
	digest.update(image.get_data())

	return (
		"%s:%d:%d:%d:%d"
		% [
			digest.finish().hex_encode(),
			image.get_width(),
			image.get_height(),
			image.get_format(),
			image.get_mipmap_count()
		]
	)
