class_name WildsShadowMesh
extends RefCounted
## Malha de uma planta para o mapa de sombra: a de verdade com só parte dos cartões de folha. Uma
## copa tem de 17 a 49 camadas de cartões recortados por alfa, uma em cima da outra; no mapa de
## sombra isso repinta os mesmos pontos dezenas de vezes (era metade do quadro no mundo aberto),
## e umas ENOUGH_LAYERS já fecham a mesma sombra recortada. Tronco, fruta e miolo da copa vão
## inteiros.

## Camadas de folha que ainda dão a sombra fechada. Copa com menos que o dobro (pinheiro,
## palmeira) fica como está.
const ENOUGH_LAYERS: float = 5.0
## Cada cartão é um quadrado solto: dois triângulos seguidos no índice.
const CARD_INDICES: int = 6
## Os cartões que ficam crescem em volta do próprio centro e cobrem as frestas dos que saíram.
const CARD_GROWTH: float = 1.2
## Um cartão virado ao acaso cobre em média metade da própria área.
const FACING_SHARE: float = 0.5
## Até tantos vértices a placa guarda o índice em 2 bytes.
const SHORT_INDEX_VERTICES: int = 65536

static var _shadow_by_mesh: Dictionary[Mesh, Mesh] = {}


## Malha de sombra de mesh (a própria, se ela não tem copa de cartões para ralear).
static func of(mesh: Mesh) -> Mesh:
	if not _shadow_by_mesh.has(mesh):
		_shadow_by_mesh[mesh] = _thinned(mesh)

	return _shadow_by_mesh[mesh]


static func _thinned(mesh: Mesh) -> Mesh:
	var shadow: ArrayMesh = ArrayMesh.new()
	var has_thinned: bool = false

	for surface in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var material: Material = mesh.surface_get_material(surface)
		var keep_one_in: int = _keep_one_in(material, arrays)
		var lods: Dictionary = {}

		if keep_one_in > 1:
			_thin_cards(arrays, keep_one_in)
			has_thinned = true
		else:
			lods = _lods_of(mesh, surface)

		shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		shadow.surface_set_material(surface, material)

	return shadow if has_thinned else mesh


## Níveis de detalhe que a importação fez para a superfície (tamanho da aresta -> índices), no
## formato que ArrayMesh recebe; sem eles o tronco iria inteiro para a sombra a qualquer distância.
static func _lods_of(mesh: Mesh, surface: int) -> Dictionary:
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


## De quantos em quantos cartões a superfície fica com um (1 = não é copa de cartões ou já é rala).
static func _keep_one_in(material: Material, arrays: Array) -> int:
	if not WildsFoliage.is_foliage_material(material):
		return 1

	if not (material as ShaderMaterial).get_shader_parameter(&"use_alpha_scissor"):
		return 1

	return maxi(floori(_layers_of(arrays) / ENOUGH_LAYERS), 1)


## Quantos cartões um raio de sol atravessa, em média, ao cruzar a copa.
static func _layers_of(arrays: Array) -> float:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bounds: AABB = AABB(positions[0], Vector3.ZERO)
	var area: float = 0.0
	var size: Vector3
	var crown_area: float

	for position in positions:
		bounds = bounds.expand(position)

	for first in range(0, indices.size(), 3):
		var corner: Vector3 = positions[indices[first]]
		var side: Vector3 = positions[indices[first + 1]] - corner

		area += side.cross(positions[indices[first + 2]] - corner).length() / 2.0

	size = bounds.size
	crown_area = PI / 4.0 * (size.x * size.y + size.y * size.z + size.z * size.x) / 3.0

	return area * FACING_SHARE / crown_area


static func _thin_cards(arrays: Array, keep_one_in: int) -> void:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kept: PackedInt32Array = PackedInt32Array()

	for first in range(0, indices.size(), CARD_INDICES * keep_one_in):
		var card: PackedInt32Array = indices.slice(first, first + CARD_INDICES)

		_grow_card(positions, card)
		kept.append_array(card)

	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_INDEX] = kept


static func _grow_card(positions: PackedVector3Array, card: PackedInt32Array) -> void:
	var corners: Dictionary[int, Vector3] = {}
	var center: Vector3 = Vector3.ZERO

	for index in card:
		corners[index] = positions[index]

	for index in corners:
		center += corners[index] / corners.size()

	for index in corners:
		positions[index] = center + (corners[index] - center) * CARD_GROWTH
