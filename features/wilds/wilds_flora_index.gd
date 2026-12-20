class_name WildsFloraIndex
extends RefCounted
## As plantas de um pedaço do mundo gerado separadas em caixas de BIN_SIZE metros: cada célula de
## fogo que acende (milhares numa explosão) acha só as vizinhas, sem percorrer o pedaço inteiro. A
## planta fica no lugar dela em chunk.flora a vida toda do pedaço (quebrada, só se esconde), então
## o índice é feito uma vez; a que sumiu de vez sai dele (forget_gone).

const BIN_SIZE: float = 4.0
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const BASIS_Y: int = 4
const ORIGIN_X: int = 3
const ORIGIN_Y: int = 7
const ORIGIN_Z: int = 11
## Golpe pequeno sem zonas (espada, soco, bicho): cabe sem abrir thread nem copiar a flora toda.
const SMALL_HIT_REACH: float = 4.0
const SMALL_HIT_LENGTH: float = 2.0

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


## A instância em offset está escondida (WildsChunkContent.NOTHING)? Sem alocar fatia.
static func is_hidden(buffer: PackedFloat32Array, offset: int) -> bool:
	return (
		buffer[offset + BASIS_Y] == 0.0
		and buffer[offset + BASIS_Y + 1] == 0.0
		and buffer[offset + BASIS_Y + 2] == 0.0
	)


## Golpe curto e sem anéis de explosão: não precisa copiar o pedaço nem abrir thread.
static func is_small_hit(hit: WildsFloraHit) -> bool:
	return (
		not hit.has_zones()
		and hit.standing_reach() <= SMALL_HIT_REACH
		and hit.impact.length <= SMALL_HIT_LENGTH
	)


## Enfileira em jobs as plantas alcançadas por um golpe pequeno sem zonas (sem copiar flora nem
## abrir thread).
static func queue_small_hit(
	contents: Array[WildsChunkContent],
	hit: WildsFloraHit,
	jobs: FrameJobs,
	on_plant: Callable,
	on_wipe: Callable
) -> void:
	for content in contents:
		var plants: Array[Vector2i] = plants_in_hit(
			content.chunk().flora, content.chunk().origin(), hit
		)

		plants.map(
			func(plant: Vector2i) -> void: jobs.push(on_plant.bind(content, plant.x, plant.y, hit))
		)

		if hit.impact.is_cut():
			jobs.push(on_wipe.bind(content, hit))


## Plantas de flora cujos pés estão no alcance de um golpe pequeno sem zonas (sem copiar flora nem
## montar o índice inteiro do pedaço).
static func plants_in_hit(
	flora: Dictionary, origin: Vector3, hit: WildsFloraHit
) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var reach: float = hit.standing_reach()
	var low_reach: float = minf(reach, hit.low_reach())
	var tall_area: Rect2 = hit.area(reach)
	var low_area: Rect2 = hit.area(low_reach)
	var corner: Vector2 = Vector2(origin.x, origin.z)

	for key: int in flora:
		var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(WildsFlora.kind_of(key))
		var is_low: bool = sort == WildsFloraBreaker.Sort.LOW
		var area: Rect2 = low_area if is_low else tall_area
		var group_reach: float = low_reach if is_low else reach

		if not WildsFloraSweep._cell_is_near(key, corner, area):
			continue

		if (
			hit.fire_reach <= 0.0
			and not hit.impact.is_cut()
			and hit.impact.energy <= WildsBreakables.RESISTANCE_BY_SORT[sort]
		):
			continue

		_collect_in_hit(key, flora[key], corner, hit, group_reach, found)

	return found


## Árvores de flora a até reach metros de center (para o machado da espada, sem indexar a relva).
static func trees_within(
	flora: Dictionary, origin: Vector3, center: Vector2, reach: float
) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var area: Rect2 = Rect2(center, Vector2.ZERO).grow(reach)
	var corner: Vector2 = Vector2(origin.x, origin.z)
	var reach_squared: float = reach * reach

	for key: int in flora:
		if WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) != WildsFloraBreaker.Sort.TREE:
			continue

		if not WildsFloraSweep._cell_is_near(key, corner, area):
			continue

		_collect_within(key, flora[key], corner, center, reach_squared, found)

	return found


@warning_ignore("integer_division")
func _add_group(key: int, buffer: PackedFloat32Array, corner: Vector2) -> void:
	for index in buffer.size() / FLOATS:
		var offset: int = index * FLOATS
		var spot: Vector2
		var bin: Vector2i

		# Escondida (WildsChunkContent.NOTHING): não há o que achar.
		if is_hidden(buffer, offset):
			continue

		spot = corner + Vector2(buffer[offset + ORIGIN_X], buffer[offset + ORIGIN_Z])
		bin = _bin_of(spot)

		if not _bins.has(bin):
			_bins[bin] = []
			_spots[bin] = PackedVector2Array()

		_bins[bin].append(Vector2i(key, index))
		_spots[bin].append(spot)


@warning_ignore("integer_division")
static func _collect_in_hit(
	key: int,
	buffer: PackedFloat32Array,
	corner: Vector2,
	hit: WildsFloraHit,
	reach: float,
	found: Array[Vector2i]
) -> void:
	for index in buffer.size() / FLOATS:
		var offset: int = index * FLOATS
		var spot: Vector2

		if is_hidden(buffer, offset):
			continue

		spot = corner + Vector2(buffer[offset + ORIGIN_X], buffer[offset + ORIGIN_Z])

		if hit.reaches(spot, reach):
			found.append(Vector2i(key, index))


@warning_ignore("integer_division")
static func _collect_within(
	key: int,
	buffer: PackedFloat32Array,
	corner: Vector2,
	center: Vector2,
	reach_squared: float,
	found: Array[Vector2i]
) -> void:
	for index in buffer.size() / FLOATS:
		var offset: int = index * FLOATS
		var spot: Vector2

		if is_hidden(buffer, offset):
			continue

		spot = corner + Vector2(buffer[offset + ORIGIN_X], buffer[offset + ORIGIN_Z])

		if spot.distance_squared_to(center) <= reach_squared:
			found.append(Vector2i(key, index))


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
