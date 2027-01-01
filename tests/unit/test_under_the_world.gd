extends GutTest
## The halls of the sealed keep lie 400 m under the world (KeepDoor.DEPTH), and what the world does
## with a spell only looks at x and z: an explosion in the dungeon dug the wood above it and felled
## its trees. Nothing of the world is as deep as WildsStreamer.UNDERWORLD, and it is put together
## around the door the hero went down by, not around him, while he is below.

const WORLD_SEED: int = 4242
const STRONG: float = 3000.0
const BLAST: float = 14.0
const DEEP: float = 400.0
## Metres between the spots of the floor that are measured.
const GRID: float = 250.0
const BOSS: StringName = &"boss_2"

var _streamer: WildsStreamer
var _scars: WildsScars
var _grass: WildsGrass
var _context: Node3D
var _spawn: Vector3
var _below: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_grass = WildsGrass.new()
	_grass.streamer = _streamer
	add_child_autoqfree(_grass)
	_scars.grass = _grass
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_spawn.y = _streamer.height_at(_spawn.x, _spawn.z)
	_below = _spawn + Vector3.DOWN * DEEP
	_context = add_child_autoqfree(Node3D.new())


func after_each() -> void:
	WildsCraterWater.clear()
	Destruction.restore_world(get_tree())


func test_an_explosion_in_the_halls_leaves_the_wood_above_alone() -> void:
	var impact: Impact = GroundBlast.impact_at(_below, BLAST, STRONG)

	Destruction.foresee(impact, _context)
	Destruction.strike(impact, _context)
	_scars.prepare_blast(_below, BLAST)
	_scars.dig_crater(_below, BLAST * GroundBlast.CRATER_SHARE, 1.0)
	_scars.scorch(_below, BLAST, 1.0)
	_scars.ignite(_below, BLAST * GroundBlast.FIRE_SHARE)
	_settle()

	assert_eq(_scars.scars(), [] as Array[WildsScar], "no crater up there")
	assert_eq(_scars.burning_cell_count(), 0, "nor fire")
	assert_eq(_streamer.breakables.sweep_count(), 0, "nobody counts its plants")
	assert_false(_scars.covers(_below), "and its ground is not the floor of the halls")
	assert_eq(Destruction.ground_under(_below, 2.0, _context), Vector3.INF)


## The same spell up there does all of it: the test above is not blind.
func test_the_same_explosion_up_there_digs_and_burns() -> void:
	var impact: Impact = GroundBlast.impact_at(_spawn, BLAST, STRONG)

	Destruction.foresee(impact, _context)
	Destruction.strike(impact, _context)
	_scars.dig_crater(_spawn, BLAST * GroundBlast.CRATER_SHARE, 1.0)
	_scars.ignite(_spawn, BLAST * GroundBlast.FIRE_SHARE)
	_settle()

	assert_eq(_scars.scars().size(), 1)
	assert_gt(_scars.burning_cell_count(), 0)
	assert_gt(_streamer.breakables.sweep_count(), 0)
	assert_true(_scars.covers(_spawn))


## A crater already open over the halls stays as it was.
func test_the_crater_above_the_halls_grows_no_deeper() -> void:
	_scars.dig_crater(_spawn, 4.0, 1.0)
	_settle()

	var dug: float = _scars.height_at(_spawn)

	_scars.dig_crater(_below, 4.0, 3.0)
	_scars.scorch(_below, 4.0, 1.0)
	_scars.ignite(_below, 4.0)
	_settle()

	assert_lt(dug, _spawn.y - 0.3, "there is one")
	assert_almost_eq(_scars.height_at(_spawn), dug, 0.01)
	assert_eq(_scars.burning_cell_count(), 0)


func test_a_blade_and_a_ball_in_the_halls_do_not_mark_the_meadow() -> void:
	var blade: Impact = Impact.new(_below, Vector3.RIGHT, 0.7, 2000.0, 12.0)
	var ball: Fireball = autofree(Fireball.new())

	blade.half_width = 3.0
	Destruction.strike(blade, _context)
	_scars._marks.take_world_impact(Impact.new(_below, Vector3.DOWN, 3.0, STRONG), ball)
	_scars._marks.open_groove(_below, _below + Vector3.RIGHT * 12.0, 1.0)
	_settle()

	assert_eq(_grass.cut_count(), 0, "the grass stands")
	assert_eq(_scars.scars(), [] as Array[WildsScar])


## The blocks of ground over the halls were loaded and dropped as he walked below, and who came
## back by the door found its meadow bare.
func test_the_world_is_put_together_around_the_door_he_went_down_by() -> void:
	var walker: Node3D = add_child_autoqfree(Node3D.new())
	var far: Vector3 = Vector3(WildsChunk.SIZE * 3.0, 0.0, 0.0)

	walker.global_position = _spawn
	_streamer.focus = walker
	await wait_process_frames(2)
	walker.global_position = _below + far
	await wait_process_frames(2)

	assert_eq(_streamer.heart(), _spawn)
	assert_eq(_streamer._focus_coords, WildsChunk.coords_of(_spawn.x, _spawn.z))
	assert_eq(_grass._last_center, Vector2(_spawn.x, _spawn.z))

	walker.global_position = _spawn + far
	await wait_process_frames(2)

	assert_eq(_streamer.heart(), _spawn + far, "above ground it goes with him again")
	assert_eq(_streamer._focus_coords, WildsChunk.coords_of(_spawn.x + far.x, _spawn.z))


func test_no_ground_is_as_deep_as_the_halls() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var places: Array[WildsPlace] = terrain.clearing.pads.places
	var keep: WildsPlace = places[places.find_custom(_is_the_keep)]
	var side: int = ceili(WildsTerrain.WORLD_HALF_SIZE * 2.0 / GRID)
	var lowest: float = INF

	for index in side * side:
		@warning_ignore("integer_division")
		var spot: Vector2 = Vector2(index % side, index / side) * GRID

		spot -= Vector2.ONE * WildsTerrain.WORLD_HALF_SIZE
		lowest = minf(lowest, terrain.height_at(spot.x, spot.y))

	gut.p("lowest ground: %.1f m" % lowest)
	assert_gt(lowest, WildsStreamer.UNDERWORLD + 50.0)

	var door: float = terrain.height_at(keep.center.x, keep.center.y)
	var roof: float = 0.0

	for title in HallsPlan.ROOMS:
		roof = maxf(roof, HallsPlan.box_of(title).end.y)

	gut.p("roof of the halls: %.1f m" % (door - KeepDoor.DEPTH + roof))
	assert_lt(door - KeepDoor.DEPTH + roof, WildsStreamer.UNDERWORLD - 50.0)


static func _is_the_keep(place: WildsPlace) -> bool:
	return place.boss_id == BOSS


func _settle() -> void:
	_streamer.breakables.flush_jobs()
	_scars.flush_jobs()
