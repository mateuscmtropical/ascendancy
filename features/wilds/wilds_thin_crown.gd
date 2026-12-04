class_name WildsThinCrown
extends RefCounted
## Malha de uma planta com só parte dos cartões de folha, para onde a copa inteira não se vê: no
## mapa de sombra e de longe. Uma copa tem de 8 a 20 camadas de cartões recortados por alfa, uma em
## cima da outra, e a placa repinta os mesmos pontos a cada uma; algumas já fecham a mesma copa.
## Tronco, fruta e miolo da copa vão inteiros, com os níveis de detalhe da importação: o motor
## escolhe o nível pela distância, e de longe a casca aceita um nível mais leve (detail_of).

enum Use { WHOLE, MIDDLE, FAR, SHADOW }

## Camadas de folha que ainda fecham a copa. Com menos que o dobro disso (pinheiro, palmeira) ela
## fica como está.
const LAYERS: Dictionary[Use, float] = {Use.MIDDLE: 5.4, Use.FAR: 3.9, Use.SHADOW: 3.0}
## Os cartões que ficam crescem em volta do próprio centro e cobrem as frestas dos que saíram.
const CARD_GROWTH: Dictionary[Use, float] = {Use.MIDDLE: 1.12, Use.FAR: 1.18, Use.SHADOW: 1.2}
## Parte do viés de LOD que sobra para a casca. Com o viés inteiro, um tronco de poucos pontos de
## largura, meio escondido pela copa, fica no nível em que cada triângulo é menor que um ponto.
const BARK_DETAIL: Dictionary[Use, float] = {Use.MIDDLE: 0.65, Use.FAR: 0.37}
const BARK_NAME: String = "Bark"
## Até este anel de pedaços em volta do jogador a copa vai inteira; no seguinte, MIDDLE.
const WHOLE_RINGS: int = 1
## Cada cartão é um hexágono solto, em leque (tools_src/trim_leaf_cards.py): quatro triângulos.
const CARD_INDICES: int = 12
## Três cantos bem separados do hexágono, pela ordem em que o leque os guarda.
const CARD_CORNERS: Array[int] = [0, 2, 8]
## Na sombra as folhas são polígonos (WildsLeafOutlines): com este erro (m) entra o mais simples.
const SIMPLE_LEAF_ERROR: float = 0.05
## Um cartão virado ao acaso cobre em média metade da própria área.
const FACING_SHARE: float = 0.5
## Até tantos vértices a placa guarda o índice em 2 bytes.
const SHORT_INDEX_VERTICES: int = 65536

static var _thin_by_use: Dictionary[Use, Dictionary] = {}


static func use_at(rings: int) -> Use:
	if rings <= WHOLE_RINGS:
		return Use.WHOLE

	return Use.MIDDLE if rings == WHOLE_RINGS + 1 else Use.FAR


## Malha de mesh para use (a própria, se ela não tem copa de cartões para ralear).
static func of(mesh: Mesh, use: Use) -> Mesh:
	var thin_by_mesh: Dictionary = _thin_by_use.get_or_add(use, {})

	if use == Use.WHOLE:
		return mesh

	if not thin_by_mesh.has(mesh):
		thin_by_mesh[mesh] = _thinned(mesh, use)

	return thin_by_mesh[mesh]


## Quanto do viés de LOD de mesh fica em use. Só a casca (sempre a primeira superfície) perde: a
## fruta some nos níveis leves, e pedra, pináculo e palmeira mostram a silhueta inteira.
static func detail_of(mesh: Mesh, use: Use) -> float:
	var is_bark: bool = mesh.surface_get_material(0).resource_name.contains(BARK_NAME)

	return BARK_DETAIL.get(use, 1.0) if is_bark else 1.0


## Deixa plants, ainda sem as plantas, pronto para trocar de malha com elas dentro: mexer numa
## instância antes de mandar todas faz o motor guardar uma cópia delas. Sem a cópia, a cada troca
## ele as lê de volta da placa de vídeo, e o quadro espera por ela.
static func allow_swaps(plants: MultiMesh) -> void:
	plants.set_instance_transform(0, Transform3D.IDENTITY)


static func _thinned(mesh: Mesh, use: Use) -> Mesh:
	var thin: ArrayMesh = ArrayMesh.new()
	var has_thinned: bool = false

	for surface in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var material: Material = mesh.surface_get_material(surface)
		var keep_one_in: int = _keep_one_in(material, arrays, LAYERS.get(use))
		var lods: Dictionary = {}

		if keep_one_in > 1:
			_thin_cards(arrays, keep_one_in, CARD_GROWTH.get(use))
			has_thinned = true
		else:
			lods = _lods_of(mesh, surface)

		if use == Use.SHADOW and keep_one_in > 1 and _outlines_of(material).size() > 0:
			lods = _cut_leaves(arrays, _outlines_of(material))
			material = _solid(material)

		thin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		thin.surface_set_material(surface, material)

	return thin if has_thinned else mesh


## Níveis de detalhe que a importação fez para a superfície (tamanho da aresta -> índices), no
## formato que ArrayMesh recebe; sem eles o tronco iria inteiro a qualquer distância.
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
static func _keep_one_in(material: Material, arrays: Array, layers: float) -> int:
	if not WildsFoliage.is_foliage_material(material):
		return 1

	if not (material as ShaderMaterial).get_shader_parameter(&"use_alpha_scissor"):
		return 1

	return maxi(floori(_layers_of(arrays) / layers), 1)


## Quantos cartões um raio atravessa, em média, ao cruzar a copa.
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


static func _thin_cards(arrays: Array, keep_one_in: int, growth: float) -> void:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kept: PackedInt32Array = PackedInt32Array()

	for first in range(0, indices.size(), CARD_INDICES * keep_one_in):
		var card: PackedInt32Array = indices.slice(first, first + CARD_INDICES)

		_grow_card(positions, card, growth)
		kept.append_array(card)

	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_INDEX] = kept


static func _grow_card(
	positions: PackedVector3Array, card: PackedInt32Array, growth: float
) -> void:
	var corners: Dictionary[int, Vector3] = {}
	var center: Vector3 = Vector3.ZERO

	for index in card:
		corners[index] = positions[index]

	for index in corners:
		center += corners[index] / corners.size()

	for index in corners:
		positions[index] = center + (corners[index] - center) * growth


## Contornos das folhas pintadas na textura de material (vazio se ninguém os mediu).
static func _outlines_of(material: ShaderMaterial) -> Dictionary:
	var leaves: Texture2D = material.get_shader_parameter(&"albedo_texture")

	return WildsLeafOutlines.BY_TEXTURE.get(leaves.resource_path, {}) if leaves != null else {}


static func _solid(material: ShaderMaterial) -> ShaderMaterial:
	var solid: ShaderMaterial = WildsFoliage.with_shader(material, WildsFoliage.SOLID_SHADER)

	solid.set_shader_parameter(&"use_alpha_scissor", false)
	solid.set_shader_parameter(&"use_albedo_texture", false)

	return solid


## Troca os cartões de arrays pelas folhas pintadas neles: opacas, a placa enche o mapa de sombra
## sem ler a textura ponto por ponto. Devolve os níveis de detalhe.
static func _cut_leaves(arrays: Array, outlines: Dictionary) -> Dictionary:
	var cards: Array[Array] = _card_planes(arrays)
	var vertices: PackedVector3Array = PackedVector3Array()
	var levels: Array[PackedInt32Array] = []

	for corners: int in outlines:
		levels.append(_leaf_indices(outlines[corners], corners, cards.size(), vertices.size()))
		vertices.append_array(_painted_leaves(cards, outlines[corners]))

	arrays.fill(null)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = levels[0]

	return {SIMPLE_LEAF_ERROR: levels[1]}


## De cada cartão, [da textura para dois lados dele, a origem, os dois lados].
static func _card_planes(arrays: Array) -> Array[Array]:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var painted: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var planes: Array[Array] = []

	for first in range(0, indices.size(), CARD_INDICES):
		var a: int = indices[first + CARD_CORNERS[0]]
		var b: int = indices[first + CARD_CORNERS[1]]
		var c: int = indices[first + CARD_CORNERS[2]]
		var tile: Vector2 = ((painted[a] + painted[b] + painted[c]) / 3.0).floor()
		var on_texture: Transform2D = Transform2D(
			painted[b] - painted[a], painted[c] - painted[a], painted[a] - tile
		)

		(
			planes
			. append(
				[
					on_texture.affine_inverse(),
					positions[a],
					positions[b] - positions[a],
					positions[c] - positions[a],
				]
			)
		)

	return planes


## Os cantos das folhas de outline em cada cartão.
static func _painted_leaves(cards: Array[Array], outline: PackedVector2Array) -> PackedVector3Array:
	var vertices: PackedVector3Array = PackedVector3Array()

	for index in cards.size() * outline.size():
		@warning_ignore("integer_division")
		var card: Array = cards[index / outline.size()]
		var place: Vector2 = card[0] * outline[index % outline.size()]

		vertices.append(card[1] + card[2] * place.x + card[3] * place.y)

	return vertices


## Os triângulos das folhas de outline (corners cantos cada), repetidos para count cartões cujos
## vértices começam em start.
static func _leaf_indices(
	outline: PackedVector2Array, corners: int, count: int, start: int
) -> PackedInt32Array:
	var of_card: PackedInt32Array = PackedInt32Array()
	var indices: PackedInt32Array = PackedInt32Array()

	for first in range(0, outline.size(), corners):
		of_card.append_array(_triangles_of(outline.slice(first, first + corners), first))

	indices.resize(of_card.size() * count)

	for index in indices.size():
		@warning_ignore("integer_division")
		var card: int = index / of_card.size()

		indices[index] = start + card * outline.size() + of_card[index % of_card.size()]

	return indices


static func _triangles_of(leaf: PackedVector2Array, first: int) -> PackedInt32Array:
	var triangles: PackedInt32Array = Geometry2D.triangulate_polygon(leaf)

	for index in triangles.size():
		triangles[index] += first

	return triangles
