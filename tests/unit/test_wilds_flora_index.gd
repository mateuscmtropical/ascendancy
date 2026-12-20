extends GutTest
## Índice das plantas de um pedaço (features/wilds/wilds_flora_index.gd) e o fogo que o usa.

const WORLD_SEED: int = 4242
const REACH: float = WildsBreakables.SPREAD_BURN_REACH
const WIDE_REACH: float = 7.0

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _view: WildsChunkView


func before_each() -> void:
	var spawn: Vector3

	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(spawn)
	_view = _streamer.views_in(Rect2(spawn.x, spawn.z, 0.0, 0.0))[0]


func test_it_finds_exactly_the_plants_within_reach() -> void:
	var foot: Vector2 = _foot_of(_low_plant())
	var index: WildsFloraIndex = WildsFloraIndex.new(_view.chunk.flora, _view.chunk.origin())
	var expected: Array[Vector2i] = index.plants_near(_view.chunk.area()).filter(
		func(plant: Vector2i) -> bool: return _foot_of(plant).distance_to(foot) <= WIDE_REACH
	)
	var found: Array[Vector2i] = index.plants_within(foot, WIDE_REACH)

	expected.sort()
	found.sort()

	assert_gt(found.size(), 1)
	assert_eq(found, expected)


## As células vizinhas alcançam as mesmas plantas: cada uma era relida umas sete vezes.
func test_a_plant_the_fire_took_is_not_looked_at_again_until_the_world_is_restored() -> void:
	var plant: Vector2i = _low_plant()
	var foot: Vector2 = _foot_of(plant)

	assert_has(_breakables._index_of(_view.chunk).plants_within(foot, REACH), plant)

	_breakables.burn_at(Vector3(foot.x, 0.0, foot.y))
	_breakables.flush_jobs()

	assert_eq(_breakables.damage_of(_view.chunk.coords).get(plant, -1), WildsBreakables.Damage.GONE)
	assert_does_not_have(_breakables._index_of(_view.chunk).plants_within(foot, REACH), plant)

	Destruction.restore_world(get_tree())

	assert_has(_breakables._index_of(_view.chunk).plants_within(foot, REACH), plant, "voltou")


func test_hidden_plants_are_detected_without_slicing_and_skipped_in_index() -> void:
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var index: WildsFloraIndex

	buffer.resize(WildsFloraIndex.FLOATS * 2)
	WildsChunk.write_transform(buffer, 0, Transform3D(Basis.IDENTITY, Vector3(2.0, 0.0, 2.0)))
	WildsChunk.write_transform(buffer, WildsFloraIndex.FLOATS, WildsChunkContent.NOTHING)

	assert_false(WildsFloraIndex.is_hidden(buffer, 0))
	assert_true(WildsFloraIndex.is_hidden(buffer, WildsFloraIndex.FLOATS))

	index = WildsFloraIndex.new({WildsFlora.Kind.FLOWER_SMALL: buffer}, Vector3.ZERO)
	assert_eq(
		index.plants_near(Rect2(Vector2.ZERO, Vector2.ONE * WildsChunk.SIZE)),
		[Vector2i(WildsFlora.Kind.FLOWER_SMALL, 0)] as Array[Vector2i]
	)


## Primeira planta miúda de chão do pedaço (chave de chunk.flora e índice).
func _low_plant() -> Vector2i:
	for key: int in _view.chunk.flora:
		if WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) == WildsFloraBreaker.Sort.LOW:
			return Vector2i(key, 0)

	return Vector2i.MAX


func _foot_of(plant: Vector2i) -> Vector2:
	var world: Vector3 = (
		_view.chunk.origin() + _view.content().base_transform(plant.x, plant.y).origin
	)

	return Vector2(world.x, world.z)
