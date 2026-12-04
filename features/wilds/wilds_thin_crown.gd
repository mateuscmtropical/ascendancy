class_name WildsThinCrown
extends RefCounted
## Malha de uma planta com só parte dos cartões de folha, para onde a copa inteira não se vê: no
## mapa de sombra e de longe. Uma copa tem de 8 a 20 camadas de cartões recortados por alfa, uma em
## cima da outra, e a placa repinta os mesmos pontos a cada uma; algumas já fecham a mesma copa.
## Tronco, fruta e miolo da copa vão inteiros, com os níveis de detalhe da importação: o motor
## escolhe o nível pela distância, e de longe a casca aceita um nível mais leve (detail_of). A copa
## inteira (WHOLE) também tem um nível, de metade dos cartões, para o meio do caminho.

enum Use { WHOLE, MIDDLE, FAR, SHADOW }

## Camadas de folha que ainda fecham a copa. Com menos que o dobro disso (pinheiro, palmeira) ela
## fica como está.
const LAYERS: Dictionary[Use, float] = {Use.MIDDLE: 5.4, Use.FAR: 3.9, Use.SHADOW: 3.0}
## Os cartões que ficam crescem em volta do próprio centro e cobrem as frestas dos que saíram.
const CARD_GROWTH: Dictionary[Use, float] = {Use.MIDDLE: 1.12, Use.FAR: 1.18, Use.SHADOW: 1.2}
## Nível leve da copa inteira: um cartão a cada tantos, crescido assim, cobre 99% do que ela cobre
## (silhueta medida de oito lados, a 64 m). Na moita faltaria uma folha em cada dez: ela é pequena
## perto de um cartão, e copa mais baixa que LEAST_CROWN metros fica como está.
const LIGHT_KEEP_ONE_IN: int = 2
const LIGHT_GROWTH: float = 1.12
const LEAST_CROWN: float = 2.0
## Erro desse nível, em lados de cartão: entra quando um tem uns 25 pontos na tela (a 37 m na
## árvore comum, a 60 m na grande).
const LIGHT_ERROR: float = 0.055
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
## Triângulos do cartão de longe, de quatro cantos.
const FAR_CARD_TRIANGLES: Array[int] = [0, 1, 2, 0, 2, 3]
const FAR_CARD_CORNERS: int = 4
## O que cada canto de um cartão leva.
const CORNER_ARRAYS: Array[Mesh.ArrayType] = [
	Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV
]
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

	if not thin_by_mesh.has(mesh):
		thin_by_mesh[mesh] = _with_light_level(mesh) if use == Use.WHOLE else _thinned(mesh, use)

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


static func _with_light_level(mesh: Mesh) -> Mesh:
	var whole: ArrayMesh = ArrayMesh.new()
	var has_level: bool = false

	for surface in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var material: Material = mesh.surface_get_material(surface)
		var lods: Dictionary = _lods_of(mesh, surface)

		if _is_tree_crown(material, arrays):
			lods = _add_light_level(arrays)
			has_level = true

		whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		whole.surface_set_material(surface, material)

	return whole if has_level else mesh


static func _is_tree_crown(material: Material, arrays: Array) -> bool:
	return (
		_is_cut_by_alpha(material)
		and WildsLeafOutlines.CARD_BY_TEXTURE.has(_texture_of(material))
		and _bounds_of(arrays[Mesh.ARRAY_VERTEX]).size.y >= LEAST_CROWN
	)


static func _is_cut_by_alpha(material: Material) -> bool:
	if not WildsFoliage.is_foliage_material(material):
		return false

	return (material as ShaderMaterial).get_shader_parameter(&"use_alpha_scissor")


## Põe em arrays, depois dos cantos da copa inteira, os dos cartões crescidos; devolve os níveis de
## detalhe.
static func _add_light_level(arrays: Array) -> Dictionary:
	var light: Array = arrays.duplicate()
	var corner_count: int = arrays[Mesh.ARRAY_VERTEX].size()
	@warning_ignore("integer_division")
	var card_count: int = arrays[Mesh.ARRAY_INDEX].size() / CARD_INDICES
	var card_side: float = sqrt(_area_of(arrays) / card_count)
	var indices: PackedInt32Array

	light[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX].duplicate()
	_thin_cards(light, LIGHT_KEEP_ONE_IN, LIGHT_GROWTH)
	indices = light[Mesh.ARRAY_INDEX]

	for index in indices.size():
		indices[index] += corner_count

	for content in Mesh.ARRAY_INDEX:
		if arrays[content] != null:
			arrays[content] = arrays[content] + light[content]

	return {card_side * LIGHT_ERROR: indices}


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
		elif keep_one_in > 1 and WildsLeafOutlines.CARD_BY_TEXTURE.has(_texture_of(material)):
			_square_cards(arrays, WildsLeafOutlines.CARD_BY_TEXTURE[_texture_of(material)])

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
	if not _is_cut_by_alpha(material):
		return 1

	return maxi(floori(_layers_of(arrays) / layers), 1)


## Quantos cartões um raio atravessa, em média, ao cruzar a copa.
static func _layers_of(arrays: Array) -> float:
	var size: Vector3 = _bounds_of(arrays[Mesh.ARRAY_VERTEX]).size
	var crown_area: float = PI / 4.0 * (size.x * size.y + size.y * size.z + size.z * size.x) / 3.0

	return _area_of(arrays) * FACING_SHARE / crown_area


static func _bounds_of(positions: PackedVector3Array) -> AABB:
	var bounds: AABB = AABB(positions[0], Vector3.ZERO)

	for position in positions:
		bounds = bounds.expand(position)

	return bounds


static func _area_of(arrays: Array) -> float:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var area: float = 0.0

	for first in range(0, indices.size(), 3):
		var corner: Vector3 = positions[indices[first]]
		var side: Vector3 = positions[indices[first + 1]] - corner

		area += side.cross(positions[indices[first + 2]] - corner).length() / 2.0

	return area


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


## Troca os cartões de seis cantos de arrays pelos de quatro em que cabe o mesmo desenho (card, em
## UV). De longe um cartão tem poucos pontos na tela, e quatro triângulos para pintá-los custam mais
## que a beira vazia que ele ganha.
static func _square_cards(arrays: Array, card: PackedVector2Array) -> void:
	var planes: Array[Array] = _card_planes(arrays)
	var old: Array = arrays.duplicate()
	var sources: Array[Vector3i] = []
	var shares: PackedVector3Array = PackedVector3Array()
	var triangles: PackedInt32Array = PackedInt32Array()
	var spin: float = (card[1] - card[0]).cross(card[2] - card[1])

	for index in planes.size() * FAR_CARD_CORNERS:
		@warning_ignore("integer_division")
		var number: int = index / FAR_CARD_CORNERS
		var first: int = number * CARD_INDICES
		var on_card: Transform2D = planes[number][0]
		var corner: int = index % FAR_CARD_CORNERS
		# O cartão que dá a volta ao contrário na textura: senão a frente dele viraria para trás.
		var is_mirrored: bool = _spin_of(old, first) * spin < 0.0
		var place: Vector2 = (
			on_card * card[FAR_CARD_CORNERS - 1 - corner if is_mirrored else corner]
		)

		shares.append(Vector3(1.0 - place.x - place.y, place.x, place.y))
		sources.append(
			Vector3i(
				old[Mesh.ARRAY_INDEX][first + CARD_CORNERS[0]],
				old[Mesh.ARRAY_INDEX][first + CARD_CORNERS[1]],
				old[Mesh.ARRAY_INDEX][first + CARD_CORNERS[2]]
			)
		)

	for index in planes.size() * FAR_CARD_TRIANGLES.size():
		@warning_ignore("integer_division")
		var number: int = index / FAR_CARD_TRIANGLES.size()
		var corner: int = FAR_CARD_TRIANGLES[index % FAR_CARD_TRIANGLES.size()]

		triangles.append(number * FAR_CARD_CORNERS + corner)

	arrays.fill(null)
	arrays[Mesh.ARRAY_INDEX] = triangles

	for content in CORNER_ARRAYS:
		if old[content] != null:
			arrays[content] = _blended(old[content], sources, shares)


## Para que lado (o sinal) o triângulo que começa no índice first dá a volta na textura.
static func _spin_of(arrays: Array, first: int) -> float:
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX].slice(first, first + 3)
	var painted: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var side: Vector2 = painted[corners[1]] - painted[corners[0]]

	return side.cross(painted[corners[2]] - painted[corners[0]])


## Cada valor é a soma de três dos de values (sources), cada um com a parte dele (shares).
static func _blended(
	values: Variant, sources: Array[Vector3i], shares: PackedVector3Array
) -> Variant:
	var blended: Variant = values.duplicate()

	blended.resize(shares.size())

	for index in shares.size():
		var from: Vector3i = sources[index]
		var share: Vector3 = shares[index]

		blended[index] = (
			values[from.x] * share.x + values[from.y] * share.y + values[from.z] * share.z
		)

	return blended


## Contornos das folhas pintadas na textura de material (vazio se ninguém os mediu).
static func _outlines_of(material: ShaderMaterial) -> Dictionary:
	return WildsLeafOutlines.BY_TEXTURE.get(_texture_of(material), {})


static func _texture_of(material: ShaderMaterial) -> String:
	var leaves: Texture2D = material.get_shader_parameter(&"albedo_texture")

	return leaves.resource_path if leaves != null else ""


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
