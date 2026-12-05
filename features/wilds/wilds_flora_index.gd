class_name WildsFloraIndex
extends RefCounted
## As plantas de um pedaço do mundo gerado separadas em caixas de BIN_SIZE metros: cada célula de
## fogo que acende (milhares numa explosão) acha só as vizinhas, sem percorrer o pedaço inteiro. A
## planta fica no lugar dela em chunk.flora a vida toda do pedaço (quebrada, só se esconde), então
## o índice é feito uma vez; a que sumiu de vez sai dele (forget_gone).

const BIN_SIZE: float = 4.0
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const BASIS_Y: int = 4
const HIDDEN: PackedFloat32Array = [0.0, 0.0, 0.0]
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11

## Caixa -> plantas dela (chave de chunk.flora e índice).
var _bins: Dictionary[Vector2i, Array] = {}
## Caixa -> pé (x, z do mundo) de cada planta dela, na mesma ordem.
var _spots: Dictionary[Vector2i, PackedVector2Array] = {}


## flora: as plantas (WildsChunk.flora) de um pedaço com o canto em origin. Pode vir de uma thread.
func _init(flora: Dictionary, origin: Vector3) -> void:
	for key: int in flora:
		_add_group(key, flora[key], Vector2(origin.x, origin.z))


## Plantas das caixas que area (metros do mundo) encosta: todas as que estão nela e umas vizinhas.
func plants_near(area: Rect2) -> Array[Vector2i]:
	var plants: Array[Vector2i] = []

	for bin in _bins_near(area):
		plants.append_array(_bins.get(bin, []))

	return plants


## Plantas com o pé (x, z do mundo) a até reach metros de center.
func plants_within(center: Vector2, reach: float) -> Array[Vector2i]:
	var plants: Array[Vector2i] = []

	for bin in _bins_near(Rect2(center, Vector2.ZERO).grow(reach)):
		_append_within(plants, bin, center, reach * reach)

	return plants


## Das plants achadas em plants_within(center, reach), as que sumiram não são achadas de novo.
func forget_gone(
	content: WildsChunkContent, plants: Array[Vector2i], center: Vector2, reach: float
) -> void:
	var bins: Array[Vector2i] = _bins_near(Rect2(center, Vector2.ZERO).grow(reach))

	for plant in plants:
		if content.base_transform(plant.x, plant.y).basis == WildsChunkContent.NOTHING.basis:
			_forget(plant, bins)


## Pé (x, y, z do mundo) e altura (w) de cada árvore do pedaço dentro de area, fora as de damage.
func whole_trees(content: WildsChunkContent, damage: Dictionary, area: Rect2) -> Array[Vector4]:
	var trees: Array[Vector4] = []

	for plant in plants_near(area):
		var kind: WildsFlora.Kind = WildsFlora.kind_of(plant.x)
		var placed: Transform3D = content.base_transform(plant.x, plant.y)
		var foot: Vector3 = placed.origin + content.chunk().origin()
		var is_tree: bool = WildsFloraBreaker.sort_of(kind) == WildsFloraBreaker.Sort.TREE

		if is_tree and area.has_point(Vector2(foot.x, foot.z)) and not damage.has(plant):
			trees.append(Vector4(foot.x, foot.y, foot.z, WildsFloraDebris.height_of(kind, placed)))

	return trees


@warning_ignore("integer_division")
func _add_group(key: int, buffer: PackedFloat32Array, corner: Vector2) -> void:
	for index in buffer.size() / FLOATS:
		var offset: int = index * FLOATS
		var spot: Vector2 = corner + Vector2(buffer[offset + ORIGIN_X], buffer[offset + ORIGIN_Z])
		var bin: Vector2i = _bin_of(spot)

		# Escondida (WildsChunkContent.NOTHING): não há o que achar.
		if buffer.slice(offset + BASIS_Y, offset + BASIS_Y + 3) == HIDDEN:
			continue

		if not _bins.has(bin):
			_bins[bin] = []
			_spots[bin] = PackedVector2Array()

		_bins[bin].append(Vector2i(key, index))
		_spots[bin].append(spot)


func _forget(plant: Vector2i, bins: Array[Vector2i]) -> void:
	for bin in bins:
		var position: int = _bins.get(bin, []).find(plant)

		if position >= 0:
			_bins[bin].remove_at(position)
			_spots[bin].remove_at(position)

			return


func _append_within(
	plants: Array[Vector2i], bin: Vector2i, center: Vector2, reach_squared: float
) -> void:
	var spots: PackedVector2Array = _spots.get(bin, PackedVector2Array())

	for position in spots.size():
		if spots[position].distance_squared_to(center) <= reach_squared:
			plants.append(_bins[bin][position])


static func _bins_near(area: Rect2) -> Array[Vector2i]:
	var first: Vector2i = _bin_of(area.position)
	var span: Vector2i = _bin_of(area.end) - first + Vector2i.ONE
	var bins: Array[Vector2i] = []

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		bins.append(first + Vector2i(offset % span.x, offset / span.x))

	return bins


static func _bin_of(spot: Vector2) -> Vector2i:
	return Vector2i((spot / BIN_SIZE).floor())
