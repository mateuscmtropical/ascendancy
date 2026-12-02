extends GutTest
## Toca do Boitatá (WildsLair, BoitataLair): a casa sai da semente do mundo, fica seca, plana, fora
## da vila e das estradas; o bicho só existe com o jogador perto.

const SEED: int = Wilds.DEFAULT_SEED
const OTHER_SEEDS: Array[int] = [7, 1234, 990017]

var _terrain: WildsTerrain
var _hub_terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)
	_hub_terrain = WildsTerrain.new(SEED, 0, WildsClearing.hub_default())


func test_the_same_seed_gives_the_same_home() -> void:
	var home: Vector3 = WildsLair.find_home(_terrain)

	assert_eq(WildsLair.find_home(WildsTerrain.new(SEED)), home)
	assert_ne(WildsLair.find_home(WildsTerrain.new(OTHER_SEEDS[0])), home)


func test_home_is_dry_flat_and_at_the_ground() -> void:
	for world_seed: int in [SEED] + OTHER_SEEDS:
		var terrain: WildsTerrain = WildsTerrain.new(world_seed)
		var home: Vector3 = WildsLair.find_home(terrain)
		var spot: Vector2 = Vector2(home.x, home.z)

		assert_true(WildsLair.is_livable(terrain, spot), "seed %d" % world_seed)
		assert_false(terrain.is_water_at(home.x, home.z), "seed %d is dry" % world_seed)
		assert_almost_eq(home.y, terrain.height_at(home.x, home.z), 0.001)
		assert_gt(terrain.normal_at(home.x, home.z).y, WildsLair.MIN_FLATNESS - 0.001)


func test_home_is_within_reach_of_the_start_but_not_on_top_of_it() -> void:
	for world_seed: int in [SEED] + OTHER_SEEDS:
		var home: Vector3 = WildsLair.find_home(WildsTerrain.new(world_seed))
		var from_origin: float = Vector2(home.x, home.z).length()

		assert_between(from_origin, WildsLair.SEARCH_DISTANCE.x, WildsLair.SEARCH_DISTANCE.y)


func test_home_is_outside_the_town_and_off_the_roads() -> void:
	var home: Vector3 = WildsLair.find_home(_hub_terrain)
	var clearing: WildsClearing = _hub_terrain.clearing

	assert_gt(clearing.distance_to_footprint(home.x, home.z), clearing.blend_width)
	assert_false(_hub_terrain.is_cleared(home.x, home.z, WildsLair.TOWN_MARGIN))
	assert_false(_hub_terrain.is_road_at(home.x, home.z, WildsLair.ROAD_MARGIN))
	assert_false(_hub_terrain.is_water_at(home.x, home.z))


func test_the_default_world_puts_it_by_the_water() -> void:
	var home: Vector3 = WildsLair.find_home(_hub_terrain)
	var spot: Vector2 = Vector2(home.x, home.z)
	var is_by_water: bool = WildsLair.is_near_water(_hub_terrain, spot)
	var is_at_forest_edge: bool = WildsLair.is_forest_edge(_hub_terrain, spot)

	assert_true(is_by_water or is_at_forest_edge, "river bank or forest edge")


func test_it_wakes_near_and_sleeps_far_with_slack_between() -> void:
	assert_true(BoitataLair.should_wake(BoitataLair.WAKE_DISTANCE - 1.0))
	assert_false(BoitataLair.should_wake(BoitataLair.WAKE_DISTANCE + 1.0))
	assert_false(BoitataLair.should_sleep(BoitataLair.WAKE_DISTANCE + 1.0))
	assert_true(BoitataLair.should_sleep(BoitataLair.SLEEP_DISTANCE + 1.0))
	assert_gt(BoitataLair.WAKE_DISTANCE, BoitataBrain.LEASH_DISTANCE + BoitataBrain.FORGET_DISTANCE)


func test_no_boitata_exists_until_the_player_comes() -> void:
	var streamer: WildsStreamer = WildsStreamer.new()
	var lair: BoitataLair = BoitataLair.new()
	var player: Node3D = Node3D.new()

	add_child_autofree(streamer)
	add_child_autofree(player)
	streamer.open_world(SEED)
	lair.streamer = streamer
	lair.prey = player
	lair.settle(streamer.terrain)
	add_child_autofree(lair)
	player.global_position = lair.home + Vector3(BoitataLair.SLEEP_DISTANCE + 50.0, 0.0, 0.0)
	streamer.load_around(lair.home)
	lair._wake_or_sleep(player.global_position)

	assert_null(lair.boitata(), "far away: nothing in the scene")

	player.global_position = lair.home + Vector3(60.0, 0.0, 0.0)
	lair._wake_or_sleep(player.global_position)

	assert_not_null(lair.boitata(), "the player came close")
	assert_almost_eq(lair.boitata().chest_point(), lair.home, Vector3.ONE * 0.05)

	player.global_position = lair.home + Vector3(BoitataLair.SLEEP_DISTANCE + 50.0, 0.0, 0.0)
	lair._wake_or_sleep(player.global_position)

	assert_null(lair.boitata(), "the player left: gone again")
