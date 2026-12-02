extends GutTest
## Destruction.restore_world no chão do mundo gerado: crateras abertas e as que ainda estavam na
## fila, o fogo, a água e a relva cortada. As plantas estão em test_wilds_breakables.gd.

const WORLD_SEED: int = 4242
const FIREBALL: float = 3.0
const SLOT: float = 30.0

var _scars: WildsScars
var _spawn: Vector3


func before_each() -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())

	streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(_spawn)


func test_dug_and_still_queued_craters_close() -> void:
	var other: Vector3 = _spawn + Vector3.RIGHT * SLOT
	var height: float = _scars.height_at(_spawn)

	_scars.dig_crater(_spawn, FIREBALL, 1.0)
	_scars.flush_jobs()
	assert_lt(_scars.height_at(_spawn), height - 0.5)
	_scars.dig_crater(other, FIREBALL, 1.0)
	_scars.ignite(other, FIREBALL)

	Destruction.restore_world(get_tree())
	_scars.flush_jobs()
	await wait_process_frames(2)

	assert_eq(_scars.scars().size(), 0)
	assert_eq(_scars.cutouts().size(), 0)
	assert_eq(_scars.burning_cell_count(), 0)
	assert_eq(WildsCraterWater.circles().size(), 0, "a água volta")
	assert_almost_eq(_scars.height_at(_spawn), height, 0.001)


func test_the_cut_grass_stands_again() -> void:
	var grass: WildsGrass = add_child_autoqfree(WildsGrass.new())

	grass.cut_along(_spawn, _spawn + Vector3.RIGHT * 8.0, 2.0)
	assert_eq(grass.cut_count(), 1)

	Destruction.restore_world(get_tree())
	assert_eq(grass.cut_count(), 0)
