extends GutTest
## O fogo da explosão cheia acende dezenas de células por quadro em cima de dezenas de pedaços do
## mundo: cada célula procura plantas só nos pedaços em que encosta.

const WORLD_SEED: int = 4242
const CHUNKS_PER_SIDE: int = 7


class FloraSpy:
	extends WildsScarFlora

	var searches: int = 0

	func burn_near(_ground: BlastGround, _world_point: Vector3, _fire_cell: float) -> void:
		searches += 1


## Procurar em todos custava 60 ms por quadro no estouro.
func test_a_fire_cell_searches_only_the_chunks_it_touches() -> void:
	var scar: WildsScar = autofree(WildsScar.for_prewarm())
	var spies: Dictionary[Vector2i, FloraSpy] = _spies()
	var middle: Vector3 = Vector3(WildsChunk.SIZE / 2.0, 0.0, WildsChunk.SIZE / 2.0)

	scar._flora_by_chunk.assign(spies)
	scar._burn_flora_near(middle)
	assert_eq(_searched(spies), [Vector2i.ZERO])

	scar._burn_flora_near(Vector3.ZERO)
	assert_eq(_searched(spies).size(), 4, "in a corner, the four around it")
	assert_eq(spies[Vector2i.ZERO].searches, 2)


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

		spies[cell - Vector2i.ONE * 3] = FloraSpy.new(content, Rect2())

	return spies


func _searched(spies: Dictionary[Vector2i, FloraSpy]) -> Array[Vector2i]:
	var found: Array[Vector2i] = []

	for coords in spies:
		if spies[coords].searches > 0:
			found.append(coords)

	return found
