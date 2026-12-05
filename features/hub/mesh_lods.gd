class_name MeshLods
extends RefCounted
## Os níveis de detalhe que a importação fez para uma superfície de malha, no formato que ArrayMesh
## recebe de volta (tamanho da aresta -> índices). Ler espera a thread de desenho: só na carga.

## Até tantos vértices a placa guarda o índice em 2 bytes.
const SHORT_INDEX_VERTICES: int = 65536


static func of(mesh: Mesh, surface: int) -> Dictionary:
	var data: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
	var index_bytes: int = 2 if data["vertex_count"] <= SHORT_INDEX_VERTICES else 4
	var lods: Dictionary = {}

	for lod: Dictionary in data.get("lods", []):
		lods[lod["edge_length"]] = _decode_indices(lod["index_data"], index_bytes)

	return lods


static func _decode_indices(bytes: PackedByteArray, index_bytes: int) -> PackedInt32Array:
	var indices: PackedInt32Array = PackedInt32Array()

	if index_bytes == 4:
		return bytes.to_int32_array()

	@warning_ignore("integer_division")
	indices.resize(bytes.size() / index_bytes)

	for index in indices.size():
		indices[index] = bytes.decode_u16(index * index_bytes)

	return indices
