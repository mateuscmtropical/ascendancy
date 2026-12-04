extends GutTest
## As espécies que enchem a mata vêm em grupos de 32 m (WildsFlora.FOREST_CELLS): a placa corta e
## escolhe o detalhe por grupo, e num de 64 m ela desenha também as árvores de trás da câmera.

const SEED: int = 20261128
## Pedaços varridos (de 3 em 3) à procura de floresta.
const SURVEY_SIDE: int = 6
const FILLING_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BROADLEAF_TALL,
	WildsFlora.Kind.BROADLEAF_SLIM,
	WildsFlora.Kind.PINE_FULL,
	WildsFlora.Kind.PINE_SLIM,
]

var _terrain: WildsTerrain
var _survey: Array[WildsChunk] = []


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)

	for index in SURVEY_SIDE * SURVEY_SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(index % SURVEY_SIDE, index / SURVEY_SIDE)

		_survey.append(WildsChunkBuilder.build(_terrain, coords * 3))


func test_the_species_that_fill_the_forest_come_in_small_groups() -> void:
	var sides: Array[float] = []

	for chunk in _survey:
		sides.append_array(_group_sides(chunk))

	assert_gt(sides.size(), 20)
	assert_lte(sides.max(), WildsChunk.SIZE / 2.0)


## Repartir a espécie só muda o grupo: nenhuma planta some, nasce ou sai do lugar.
func test_small_groups_hold_the_same_plants_as_one_big_group() -> void:
	var apart: Array[Array] = _plants_by_kind()
	var together: Array[Array]

	_set_cells(1)
	together = _plants_by_kind()
	_set_cells(WildsFlora.FOREST_CELLS)

	for index in FILLING_KINDS.size():
		assert_gt(apart[index].size(), 0, WildsFlora.Kind.find_key(FILLING_KINDS[index]))
		assert_eq(apart[index], together[index])


func _set_cells(cells: int) -> void:
	for kind in FILLING_KINDS:
		WildsFlora.rules()[kind].in_cells(cells)


## De cada espécie, onde estão as plantas dela em toda a varredura, numa ordem que não muda com o
## grupo.
func _plants_by_kind() -> Array[Array]:
	var chunks: Array = _survey.map(
		func(chunk: WildsChunk) -> WildsChunk:
			return WildsChunkBuilder.build(_terrain, chunk.coords)
	)
	var plants_by_kind: Array[Array] = []

	for kind in FILLING_KINDS:
		var plants: Array = chunks.map(_plants_of.bind(kind)).reduce(
			func(all: Array, own: Array) -> Array: return all + own
		)

		plants.sort()
		plants_by_kind.append(plants)

	return plants_by_kind


## [pedaço, transformação] de cada planta da espécie.
func _plants_of(chunk: WildsChunk, kind: WildsFlora.Kind) -> Array[Array]:
	var floats: PackedFloat32Array = PackedFloat32Array()
	var plants: Array[Array] = []

	for key: int in chunk.flora:
		if WildsFlora.kind_of(key) == kind:
			floats.append_array(chunk.flora[key])

	for start in range(0, floats.size(), WildsChunk.TRANSFORM_FLOATS):
		var placed: Array = Array(floats.slice(start, start + WildsChunk.TRANSFORM_FLOATS))

		plants.append([chunk.coords.x, chunk.coords.y] + placed)

	return plants


## Lado maior (m) da área em que estão os pés das plantas de cada grupo.
func _group_sides(chunk: WildsChunk) -> Array[float]:
	var sides: Array[float] = []

	for key: int in chunk.flora:
		if WildsFlora.kind_of(key) in FILLING_KINDS:
			sides.append(_group_side(chunk.flora[key]))

	return sides


@warning_ignore("integer_division")
func _group_side(plants: PackedFloat32Array) -> float:
	var area: Rect2 = Rect2(_foot(plants, 0), Vector2.ZERO)

	for plant in plants.size() / WildsChunk.TRANSFORM_FLOATS:
		area = area.expand(_foot(plants, plant))

	return maxf(area.size.x, area.size.y)


func _foot(plants: PackedFloat32Array, plant: int) -> Vector2:
	var start: int = plant * WildsChunk.TRANSFORM_FLOATS

	return Vector2(plants[start + WildsFlora.ORIGIN_X], plants[start + WildsFlora.ORIGIN_Z])
