extends GutTest
## O plano do andar 1 desenhado pelo dono: lago grande com ilha e bandos pelo mapa todo.


func test_the_great_lake_holds_water_and_its_island_stays_dry() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var lake: WildsGreatLake = terrain.great_lake
	var open_water: Vector2 = WildsGreatLake.CENTER + Vector2(WildsGreatLake.RADIUS * 0.6, 0.0)
	var island: Vector2 = WildsGreatLake.CENTER

	assert_not_null(lake, "floor 1 has the owner's lake")
	assert_true(terrain.is_water_at(open_water.x, open_water.y))
	assert_false(terrain.is_water_at(island.x, island.y), "the mini boss island is dry")


func test_other_floors_have_no_great_lake() -> void:
	assert_null(WildsTerrain.new(Wilds.DEFAULT_SEED, 1, null).great_lake)


func test_the_lake_surface_covers_only_the_circle() -> void:
	var lake: WildsGreatLake = WildsGreatLake.new(func(_x: float, _z: float) -> float: return 10.0)
	var inside: Rect2 = Rect2(WildsGreatLake.CENTER - Vector2(32.0, 32.0), Vector2(64.0, 64.0))
	var far: Rect2 = Rect2(Vector2.ZERO, Vector2(64.0, 64.0))

	assert_eq(lake.surface_in(inside).size() % 3, 0)
	assert_gt(lake.surface_in(inside).size(), 0)
	assert_eq(lake.surface_in(far).size(), 0)


func test_creatures_live_all_over_the_floor_but_not_in_the_towns() -> void:
	var layout: FloorLayout = FloorLayout.of_floor(1)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var sites: Array[CreatureRings.Site] = CreatureWildSites.place(layout, random)
	var far: Array = sites.filter(
		func(site: CreatureRings.Site) -> bool:
			return Vector2(site.spot.x, site.spot.z).length() > 3500.0
	)

	assert_gt(sites.size(), 500, "the whole 10 km has bands")
	assert_gt(far.size(), 50, "even near the border")
	assert_false(sites.any(_is_settled.bind(layout)), "no band inside a city, village or post")


func test_bandits_hold_every_camp_and_the_taken_post() -> void:
	var layout: FloorLayout = FloorLayout.of_floor(1)
	var sites: Array[CreatureRings.Site] = CreatureWildSites.place(
		layout, RandomNumberGenerator.new()
	)
	var taken: Dictionary = layout.posts[1]

	assert_true(taken.get("taken_by_bandits", false), "the middle post is the taken one")
	assert_true(_has_bandits_near(sites, FloorLayout.spot_of(taken), 200.0), "the taken post")

	for camp: Dictionary in layout.bandit_camps:
		assert_true(_has_bandits_near(sites, FloorLayout.spot_of(camp), 200.0))


func test_every_place_of_the_plan_stands_clear_of_the_border_range() -> void:
	var layout: FloorLayout = FloorLayout.of_floor(1)
	var places: Array = layout.towns + layout.posts + layout.bandit_camps + layout.bosses

	for place: Dictionary in places:
		var reach: float = place.get("size", 0.0) / 2.0 + place.get("radius", 0.0)
		var far: Vector2 = FloorLayout.spot_of(place).abs() + Vector2(reach, reach)

		assert_eq(WildsTerrain.edge_share(far.x, far.y), 0.0, str(place.get("name")))


static func _is_settled(site: CreatureRings.Site, layout: FloorLayout) -> bool:
	return (
		layout.is_settled_at(Vector2(site.spot.x, site.spot.z))
		and site.species != Creature.Species.BANDIT
	)


static func _has_bandits_near(
	sites: Array[CreatureRings.Site], spot: Vector2, reach: float
) -> bool:
	return sites.any(
		func(site: CreatureRings.Site) -> bool:
			return (
				site.species == Creature.Species.BANDIT
				and Vector2(site.spot.x, site.spot.z).distance_to(spot) < reach
			)
	)
