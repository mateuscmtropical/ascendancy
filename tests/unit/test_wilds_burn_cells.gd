extends GutTest
## O fogo que corre no chão queimando as plantas do mundo gerado (WildsBreakables.burn_at): cada
## célula que acende queima o que está encostado nela, e a célula onde nada sobrou não faz trabalho
## nenhum (na explosão cheia são três de cada quatro).

const WORLD_SEED: int = 4242
const CELL_SIZE: float = 1.0
const SPAN: int = 12


## Índice que conta quantas vezes uma célula de fogo pediu para esquecer plantas nele.
class CountedIndex:
	extends WildsFloraIndex

	var forget_calls: int = 0

	func forget_gone(
		content: WildsChunkContent, plants: Array[Vector2i], center: Vector2, reach: float
	) -> void:
		forget_calls += 1
		super(content, plants, center, reach)


var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)


func test_every_plant_beside_a_lit_cell_burns_and_the_rest_stays() -> void:
	var content: WildsChunkContent = _content_at(_spawn)
	var reach: float = WildsBreakables.SPREAD_BURN_REACH * CELL_SIZE
	var index: WildsFloraIndex = WildsFloraIndex.new(
		content.chunk().flora, content.chunk().origin()
	)
	var near: Array[Vector2i] = index.plants_within(Vector2(_spawn.x, _spawn.z), reach)
	var far: Array[Vector2i] = index.plants_within(Vector2(_spawn.x, _spawn.z), reach * 6.0)

	far = far.filter(func(plant: Vector2i) -> bool: return not near.has(plant))
	near = near.filter(_burns_away.bind(content))
	assert_gt(near.size(), 0, "há relva ou moita encostada na célula")

	_breakables.burn_at(_spawn, CELL_SIZE)
	_breakables.flush_jobs()

	for plant in near:
		assert_eq(
			_breakables.damage_of(content.chunk().coords).get(plant, -1),
			WildsBreakables.Damage.GONE
		)

	for plant in far:
		assert_false(_breakables.damage_of(content.chunk().coords).has(plant), "longe não queima")


## Na explosão cheia três de cada quatro células que acendem já não têm planta nenhuma em volta:
## nelas o fogo não monta golpe nem mexe no índice.
func test_a_cell_lit_where_everything_burned_leaves_the_index_alone() -> void:
	var content: WildsChunkContent = _content_at(_spawn)
	var counted: CountedIndex = CountedIndex.new(content.chunk().flora, content.chunk().origin())
	var cells: Array[Vector3] = _cells_around(_spawn)

	_breakables._index_by_chunk[content.chunk().coords] = counted
	cells.map(func(cell: Vector3) -> void: _breakables.burn_at(cell, CELL_SIZE))
	_breakables.flush_jobs()
	assert_gt(counted.forget_calls, 0, "a primeira passada queima e esquece")

	counted.forget_calls = 0
	cells.map(func(cell: Vector3) -> void: _breakables.burn_at(cell, CELL_SIZE))
	_breakables.flush_jobs()

	assert_eq(counted.forget_calls, 0, "onde tudo já queimou a célula não faz nada")


func _content_at(spot: Vector3) -> WildsChunkContent:
	return _streamer.views_in(Rect2(spot.x, spot.z, 0.0, 0.0))[0].content()


## Relva, flor, seixo e moita queimam e somem; árvore vira tronco preto e também sai do desenho.
func _burns_away(plant: Vector2i, content: WildsChunkContent) -> bool:
	var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(WildsFlora.kind_of(plant.x))
	var placed: Transform3D = content.base_transform(plant.x, plant.y)

	return (
		placed.basis != WildsChunkContent.NOTHING.basis
		and sort in [WildsFloraBreaker.Sort.LOW, WildsFloraBreaker.Sort.SHRUB]
	)


## Células de fogo de CELL_SIZE metros num quadrado de SPAN de lado em volta de center, todas no
## mesmo pedaço do mundo.
func _cells_around(center: Vector3) -> Array[Vector3]:
	var cells: Array[Vector3] = []

	for cell in SPAN * SPAN:
		@warning_ignore("integer_division")
		var offset: Vector3 = Vector3(cell % SPAN - SPAN / 2, 0.0, cell / SPAN - SPAN / 2)

		cells.append(center + offset * CELL_SIZE)

	return cells
