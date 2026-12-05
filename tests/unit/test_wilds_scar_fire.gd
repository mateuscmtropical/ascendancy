extends GutTest
## O fogo da explosão cheia acende dezenas de células por quadro em cima de dezenas de pedaços do
## mundo: as caixas de plantas que elas alcançam são vistas numa thread, uma vez só por leva.

const WORLD_SEED: int = 4242
const CHUNKS_PER_SIDE: int = 3


class FloraSpy:
	extends WildsScarFlora

	var searched: Array[Vector2i] = []
	var is_waited_for: bool = false
	var is_searched_on_the_main_thread: bool = false

	func burnt_in(bin: Vector2i, _burn_at: Callable, _shown: PackedByteArray) -> PackedInt32Array:
		searched.append(bin)
		is_searched_on_the_main_thread = OS.get_thread_caller_id() == OS.get_main_thread_id()

		return PackedInt32Array()

	func finish() -> void:
		is_waited_for = true


class CountingFlora:
	extends FloraSpy

	var is_counted: bool = false

	func is_ready() -> bool:
		return is_counted


## Procurar em todos os pedaços custava 60 ms por quadro no estouro.
func test_a_fire_cell_searches_only_the_chunks_it_touches() -> void:
	var scar: WildsScar = add_child_autofree(WildsScar.for_prewarm())
	var spies: Dictionary[Vector2i, FloraSpy] = _spies()
	var middle: Vector3 = Vector3(WildsChunk.SIZE / 2.0, 0.0, WildsChunk.SIZE / 2.0)

	scar._flora_by_chunk.assign(spies)
	scar._burn_flora(PackedVector3Array([middle]))
	_pass_batch(scar)
	assert_eq(_searched(spies), [Vector2i.ZERO])

	scar._burn_flora(PackedVector3Array([Vector3.ZERO]))
	_pass_batch(scar)
	assert_eq(_searched(spies).size(), 4, "num canto, os quatro em volta")


## Cada célula procurar sozinha nas caixas das vizinhas custava 7 ms por quadro no estouro, e depois
## 1 ms, o teto da fila: agora quem procura é uma thread, que já sai quando as células acendem.
func test_cells_side_by_side_search_each_bin_once_off_the_main_thread() -> void:
	var scar: WildsScar = add_child_autofree(WildsScar.for_prewarm())
	var spies: Dictionary[Vector2i, FloraSpy] = _spies()
	var bins: Dictionary[Vector2i, bool] = {}
	var spy: FloraSpy = spies[Vector2i.ZERO]
	var cells: PackedVector3Array = PackedVector3Array()

	scar._flora_by_chunk.assign(spies)

	for step in 4:
		var cell: Vector3 = Vector3(20.0 + step * scar.fire.cell_size, 0.0, 20.0)

		cells.append(cell)

		for bin in WildsScarFlora.bins_near(cell, scar.fire.cell_size):
			bins[bin] = true

	scar._burn_flora(cells)
	assert_true(scar._burn_thread.is_busy() or scar._burnt != null, "a leva sai ao acender")

	_pass_batch(scar)
	assert_eq(spy.searched.size(), bins.size())
	assert_false(spy.is_searched_on_the_main_thread)
	assert_false(scar.is_processing())


## Células que acendem com a thread ainda na leva de antes vão juntas na leva seguinte.
func test_cells_lit_while_the_thread_is_busy_go_in_the_next_batch() -> void:
	var scar: WildsScar = add_child_autofree(WildsScar.for_prewarm())
	var spies: Dictionary[Vector2i, FloraSpy] = _spies()
	var spy: FloraSpy = spies[Vector2i.ZERO]
	var first: Vector3 = Vector3(20.0, 0.0, 20.0)
	var second: Vector3 = Vector3(40.0, 0.0, 40.0)
	var wanted: int = WildsScarFlora.bins_near(first, scar.fire.cell_size).size()

	scar._flora_by_chunk.assign(spies)
	scar._burn_flora(PackedVector3Array([first]))
	scar._burn_flora(PackedVector3Array([second]))
	assert_eq(scar._lit_points.size(), 1, "a segunda espera")

	_pass_batch(scar)
	_pass_batch(scar)
	assert_eq(spy.searched.size(), wanted * 2)
	assert_false(scar.is_processing())


## As plantas de um pedaço são contadas numa thread; esperar por ela no meio do estouro segurava o
## quadro. A caixa espera até a conta acabar.
func test_a_bin_whose_plants_are_still_being_counted_waits_without_holding_the_frame() -> void:
	var scar: WildsScar = add_child_autofree(WildsScar.for_prewarm())
	var spies: Dictionary[Vector2i, FloraSpy] = _spies()
	var counting: CountingFlora = CountingFlora.new(spies[Vector2i.ZERO]._content, Rect2())
	var wanted: int = WildsScarFlora.bins_near(Vector3(20.0, 0.0, 20.0), scar.fire.cell_size).size()

	spies[Vector2i.ZERO] = counting
	scar._flora_by_chunk.assign(spies)
	scar._burn_flora(PackedVector3Array([Vector3(20.0, 0.0, 20.0)]))
	_pass_batch(scar)
	_pass_batch(scar)

	assert_eq(counting.searched.size(), 0)
	assert_true(scar.is_processing(), "e não esquece as caixas")

	counting.is_counted = true
	_pass_batch(scar)

	assert_eq(counting.searched.size(), wanted)
	assert_false(scar.is_processing())


## A thread que conta as plantas escreve nelas até acabar, e só o chão as segura: ao sair da cena
## ele espera por ela.
func test_a_scar_that_leaves_the_scene_waits_for_the_plant_count() -> void:
	var scar: WildsScar = autofree(WildsScar.for_prewarm())
	var spies: Dictionary[Vector2i, FloraSpy] = _spies()

	scar._flora_by_chunk.assign(spies)
	scar._exit_tree()

	assert_true(spies.values().all(func(spy: FloraSpy) -> bool: return spy.is_waited_for))


## Um quadro entrega a leva à thread e o seguinte, com ela pronta, a aplica.
func _pass_batch(scar: WildsScar) -> void:
	scar._process(0.0)

	while scar._burn_thread.is_busy():
		OS.delay_msec(1)

	scar._process(0.0)


func _spies() -> Dictionary[Vector2i, FloraSpy]:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var spawn: Vector3
	var content: WildsChunkContent
	var spies: Dictionary[Vector2i, FloraSpy] = {}

	streamer.open_world(WORLD_SEED)
	spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(spawn)
	content = streamer.views_in(Rect2(spawn.x, spawn.z, 1.0, 1.0))[0].content()

	for index in CHUNKS_PER_SIDE * CHUNKS_PER_SIDE:
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(index % CHUNKS_PER_SIDE, index / CHUNKS_PER_SIDE)

		spies[cell - Vector2i.ONE] = FloraSpy.new(content, Rect2())

	return spies


func _searched(spies: Dictionary[Vector2i, FloraSpy]) -> Array[Vector2i]:
	var found: Array[Vector2i] = []

	for coords in spies:
		if not spies[coords].searched.is_empty():
			found.append(coords)

	return found
