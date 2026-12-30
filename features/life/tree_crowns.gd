class_name TreeCrowns
extends RefCounted
## Copas das árvores (meio, raio e tipo de folha), em células de 64 m, para pendurar as folhas
## que caem perto do jogador (LeafFall). As do mundo gerado entram e saem com os pedaços; as da
## vila entram uma vez, pelos nós da cena.

enum Leaf { GREEN, OLD, PETAL_PINK, PETAL_YELLOW }

## Lado da célula: o mesmo do pedaço do mundo gerado, então a célula de um pedaço é a coord dele.
const CELL: float = WildsChunk.SIZE
## x = altura de onde as folhas caem (embaixo da copa), y = raio da copa (medidos nos modelos,
## escala 1), z = folha.
const CROWN_BY_KIND: Dictionary[WildsFlora.Kind, Vector3] = {
	WildsFlora.Kind.BROADLEAF_ROUND: Vector3(4.0, 2.2, Leaf.GREEN),
	WildsFlora.Kind.BROADLEAF_TALL: Vector3(4.2, 2.2, Leaf.GREEN),
	WildsFlora.Kind.BROADLEAF_SLIM: Vector3(5.0, 2.0, Leaf.GREEN),
	WildsFlora.Kind.BROADLEAF_FULL: Vector3(5.0, 2.0, Leaf.GREEN),
	WildsFlora.Kind.BROADLEAF_WIDE: Vector3(4.0, 2.0, Leaf.GREEN),
	WildsFlora.Kind.APPLE_TREE: Vector3(2.6, 2.6, Leaf.GREEN),
	WildsFlora.Kind.ORANGE_TREE: Vector3(2.6, 2.4, Leaf.GREEN),
	WildsFlora.Kind.OLD_TREE_WIDE: Vector3(6.0, 8.0, Leaf.OLD),
	WildsFlora.Kind.OLD_TREE_TALL: Vector3(6.5, 6.5, Leaf.OLD),
	WildsFlora.Kind.BLOOM_TREE: Vector3(4.0, 4.0, Leaf.PETAL_PINK),
	WildsFlora.Kind.TIER_TREE_WIDE: Vector3(4.6, 4.2, Leaf.GREEN),
	WildsFlora.Kind.TIER_TREE_BENT: Vector3(4.2, 3.6, Leaf.GREEN),
}
const CROWN_BY_TOWN_MODEL: Dictionary[String, Vector3] = {
	"old_tree_1": Vector3(6.0, 8.0, Leaf.OLD),
	"old_tree_2": Vector3(6.0, 6.5, Leaf.OLD),
	"old_tree_3": Vector3(6.0, 7.5, Leaf.OLD),
	"old_tree_4": Vector3(6.0, 8.0, Leaf.OLD),
	"old_tree_5": Vector3(6.0, 7.5, Leaf.OLD),
	"old_tree_6": Vector3(6.0, 7.5, Leaf.OLD),
	"tree_bloom_1": Vector3(4.0, 4.0, Leaf.PETAL_PINK),
	"tree_bloom_2": Vector3(4.0, 4.0, Leaf.PETAL_YELLOW),
}
## Floats da transformação do MultiMesh até a escala em y e a origem em y.
const SCALE_Y: int = 5
const ORIGIN_Y: int = 7
## As 9 células em volta (e a do meio) de onde saem as copas mais perto.
const NEIGHBOR_CELLS: Array[Vector2i] = [
	Vector2i(-1, -1),
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(-1, 0),
	Vector2i(0, 0),
	Vector2i(1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
	Vector2i(1, 1),
]

## Célula -> copas: x, z do meio e y de onde as folhas caem, no mundo, e w = raio.
var _wild_crowns: Dictionary[Vector2i, PackedVector4Array] = {}
var _wild_leaves: Dictionary[Vector2i, PackedByteArray] = {}
var _town_crowns: Dictionary[Vector2i, PackedVector4Array] = {}
var _town_leaves: Dictionary[Vector2i, PackedByteArray] = {}
## Resultado da última busca (nearest), reaproveitado para não alocar a cada busca.
var _best_crowns: PackedVector4Array = PackedVector4Array()
var _best_leaves: PackedByteArray = PackedByteArray()
var _best_distances: PackedFloat32Array = PackedFloat32Array()
var _last_found: int = -1
var _search_from: Vector3 = Vector3.ZERO
var _search_reach_sq: float = 0.0
var _worst_slot_index: int = 0
var _worst_dist_sq: float = INF


static func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func add_chunk(chunk: WildsChunk) -> void:
	var crowns: PackedVector4Array = PackedVector4Array()
	var leaves: PackedByteArray = PackedByteArray()
	var corner: Vector3 = Vector3(chunk.coords.x, 0.0, chunk.coords.y) * WildsChunk.SIZE

	for key in chunk.flora:
		_append_kind(chunk.flora[key], WildsFlora.kind_of(key), corner, crowns, leaves)

	if crowns.is_empty():
		return

	_last_found = -1
	_wild_crowns[chunk.coords] = crowns
	_wild_leaves[chunk.coords] = leaves


func remove_chunk(coords: Vector2i) -> void:
	_last_found = -1
	_wild_crowns.erase(coords)
	_wild_leaves.erase(coords)


## Árvores da vila: filhos de `trees` instanciados de um modelo de CROWN_BY_TOWN_MODEL.
func add_town_trees(trees: Node3D) -> void:
	_last_found = -1
	for tree in trees.get_children():
		_add_town_tree(tree as Node3D)


func crown_count() -> int:
	var count: int = 0

	for cell in _wild_crowns:
		count += _wild_crowns[cell].size()

	for cell in _town_crowns:
		count += _town_crowns[cell].size()

	return count


## As `wanted` copas mais perto de `point` (até `reach` metros), sem ordem; o resultado vale até a
## próxima busca: leia com found_crown e found_leaf.
func nearest(point: Vector3, wanted: int, reach: float) -> int:
	var reach_sq: float = reach * reach

	# Nem o ponto nem o conjunto de copas mudaram desde a consulta anterior.
	if (
		_last_found >= 0 and _search_from == point and _best_crowns.size() == wanted
		and _search_reach_sq == reach_sq
	):
		return _last_found

	var center: Vector2i = cell_of(point)

	_best_crowns.resize(wanted)
	_best_leaves.resize(wanted)
	_best_distances.resize(wanted)
	_best_distances.fill(INF)
	_search_from = point
	_search_reach_sq = reach_sq
	_worst_slot_index = 0
	_worst_dist_sq = INF

	if wanted <= 0:
		_last_found = 0
		return 0

	for offset in NEIGHBOR_CELLS:
		_offer_cell(_wild_crowns, _wild_leaves, center + offset)
		_offer_cell(_town_crowns, _town_leaves, center + offset)

	_last_found = _count_found()
	return _last_found


func found_crown(index: int) -> Vector4:
	return _best_crowns[index]


func found_leaf(index: int) -> Leaf:
	return _best_leaves[index] as Leaf


func _append_kind(
	plants: PackedFloat32Array,
	kind: WildsFlora.Kind,
	corner: Vector3,
	crowns: PackedVector4Array,
	leaves: PackedByteArray
) -> void:
	var plant_count: int = plants.size() / WildsChunk.TRANSFORM_FLOATS

	if not CROWN_BY_KIND.has(kind):
		return

	for plant in plant_count:
		var base: int = plant * WildsChunk.TRANSFORM_FLOATS
		var foot: Vector3 = Vector3(
			plants[base + WildsFlora.ORIGIN_X],
			plants[base + ORIGIN_Y],
			plants[base + WildsFlora.ORIGIN_Z]
		)

		_append_crown(crowns, leaves, corner + foot, CROWN_BY_KIND[kind], plants[base + SCALE_Y])


func _add_town_tree(tree: Node3D) -> void:
	var model: String = tree.scene_file_path.get_file().get_basename() if tree else ""
	var cell: Vector2i

	if not CROWN_BY_TOWN_MODEL.has(model):
		return

	cell = cell_of(tree.global_position)

	if not _town_crowns.has(cell):
		_town_crowns[cell] = PackedVector4Array()
		_town_leaves[cell] = PackedByteArray()

	_append_crown(
		_town_crowns[cell],
		_town_leaves[cell],
		tree.global_position,
		CROWN_BY_TOWN_MODEL[model],
		tree.scale.y
	)


func _append_crown(
	crowns: PackedVector4Array, leaves: PackedByteArray, foot: Vector3, crown: Vector3, size: float
) -> void:
	crowns.append(Vector4(foot.x, foot.y + crown.x * size, foot.z, crown.y * size))
	leaves.append(int(crown.z))


func _offer_cell(
	crowns_by_cell: Dictionary[Vector2i, PackedVector4Array],
	leaves_by_cell: Dictionary[Vector2i, PackedByteArray],
	cell: Vector2i
) -> void:
	if not crowns_by_cell.has(cell):
		return

	var crowns: PackedVector4Array = crowns_by_cell[cell]
	var leaves: PackedByteArray = leaves_by_cell[cell]

	# A maioria fica fora das melhores. Leia a folha e atualize o pior slot
	# só para as que realmente entram no resultado, na mesma ordem de antes.
	for index in crowns.size():
		var crown: Vector4 = crowns[index]
		var dx: float = crown.x - _search_from.x
		var dz: float = crown.z - _search_from.z
		var dist_sq: float = dx * dx + dz * dz

		if dist_sq > _search_reach_sq or dist_sq >= _worst_dist_sq:
			continue

		_best_distances[_worst_slot_index] = dist_sq
		_best_crowns[_worst_slot_index] = crown
		_best_leaves[_worst_slot_index] = leaves[index]
		_refresh_worst()


func _refresh_worst() -> void:
	var worst: int = 0
	var worst_dist: float = _best_distances[0]

	for slot in range(1, _best_distances.size()):
		if _best_distances[slot] > worst_dist:
			worst = slot
			worst_dist = _best_distances[slot]

	_worst_slot_index = worst
	_worst_dist_sq = worst_dist


## Junta as achadas no começo da lista e diz quantas são.
func _count_found() -> int:
	var found: int = 0

	for slot in _best_distances.size():
		if is_inf(_best_distances[slot]):
			continue

		_best_crowns[found] = _best_crowns[slot]
		_best_leaves[found] = _best_leaves[slot]
		_best_distances[found] = _best_distances[slot]
		found += 1

	return found
