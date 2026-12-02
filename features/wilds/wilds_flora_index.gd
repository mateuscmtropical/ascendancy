class_name WildsFloraIndex
extends RefCounted
## As plantas de um pedaço do mundo gerado separadas em caixas de BIN_SIZE metros: cada célula de
## fogo que acende (milhares numa explosão) acha só as vizinhas, sem percorrer o pedaço inteiro. A
## planta fica no lugar dela em chunk.flora a vida toda do pedaço (quebrada, só se esconde), então
## o índice é feito uma vez.

const BIN_SIZE: float = 4.0
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11

## Caixa -> plantas dela (chave de chunk.flora e índice).
var _bins: Dictionary[Vector2i, Array] = {}


func _init(chunk: WildsChunk) -> void:
	var corner: Vector2 = Vector2(chunk.origin().x, chunk.origin().z)

	for key: int in chunk.flora:
		_add_group(key, chunk.flora[key], corner)


## Plantas das caixas que area (metros do mundo) encosta: todas as que estão nela e umas vizinhas.
func plants_near(area: Rect2) -> Array[Vector2i]:
	var first: Vector2i = _bin_of(area.position)
	var span: Vector2i = _bin_of(area.end) - first + Vector2i.ONE
	var plants: Array[Vector2i] = []

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var bin: Vector2i = first + Vector2i(offset % span.x, offset / span.x)

		plants.append_array(_bins.get(bin, []))

	return plants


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

		if not _bins.has(bin):
			_bins[bin] = []

		_bins[bin].append(Vector2i(key, index))


static func _bin_of(spot: Vector2) -> Vector2i:
	return Vector2i((spot / BIN_SIZE).floor())
