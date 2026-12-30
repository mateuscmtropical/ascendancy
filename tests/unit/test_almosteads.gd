extends GutTest
## As aldeias dos slimes grandes (pedido do dono, 24/12: "nem deveria ter tão perto das cidades,
## deveria ficar mais afastado, e algumas comunidades dele seria bom"): longe de toda cidade e
## posto, em chão manso e seco, com caça em volta, e inteiras quando se montam.

const FROM_TOWN: float = 900.0
const FROM_POST: float = 500.0
## Um riacho na trilha se passa com água até o joelho.
const WADED: float = 0.55

var _terrain: WildsTerrain
var _layout: FloorLayout


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_layout = FloorLayout.of_floor(1)


func test_great_slimes_live_and_hunt_far_from_every_town_and_post() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var great: Array[Vector2] = []

	random.seed = Wilds.DEFAULT_SEED

	for home in AlmosteadGround.homes():
		great.append(home.at)

	for site in CreatureWildSites.place(_layout, random):
		if site.has_leader and site.species == Creature.Species.SLIME:
			great.append(Vector2(site.spot.x, site.spot.z))

	assert_gt(AlmosteadGround.homes().size(), 3, "algumas comunidades")
	assert_gt(great.size(), 30, "e bandos de caça em volta delas")

	for at in great:
		assert_gt(_from_towns(at), FROM_TOWN, "%s fica longe das cidades" % at)
		assert_gt(_from_posts(at), FROM_POST, "%s fica longe dos postos" % at)


func test_wolves_and_boars_live_round_them_and_no_other_group_in_them() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var game: Dictionary[int, int] = {}

	random.seed = Wilds.DEFAULT_SEED

	for site in CreatureWildSites.place(_layout, random):
		var spot: Vector2 = Vector2(site.spot.x, site.spot.z)

		assert_gt(
			AlmosteadGround.distance_to_home(spot.x, spot.y), AlmosteadGround.OWN - 0.01, "é deles"
		)

		if CreatureWildSites.is_hunted(spot):
			game[site.species] = game.get(site.species, 0) + 1

	for species: Creature.Species in [Creature.Species.WOLF, Creature.Species.BOAR]:
		assert_gt(game.get(species, 0), AlmosteadGround.homes().size() * 10, "há caça")

	assert_false(game.has(Creature.Species.COW), "rebanho não pasta ali")


func test_each_stands_on_calm_dry_ground_with_a_trail_to_the_road() -> void:
	for home in AlmosteadGround.homes():
		var trails: WildsTrails = _terrain.clearing.trails

		assert_gt(trails.edge_at(home.at.x, home.at.y), 19.9, "%d fora da estrada" % home.number)
		assert_true(_terrain.is_road_at(home.at.x, home.at.y), "sem árvore no meio")
		assert_almost_eq(_terrain.height_at(home.at.x, home.at.y), home.level, 2.6)

		for step in 24:
			var edge: Vector2 = home.at + Vector2.from_angle(TAU * step / 24.0) * 26.0

			assert_false(_terrain.is_water_at(edge.x, edge.y), "%d é seco" % home.number)
			assert_lt(absf(_terrain.height_at(edge.x, edge.y) - home.level), 1.5)

		for step in int(home.trail / 5.0):
			var at: Vector2 = home.beside(home.sway(step * 5.0), step * 5.0)

			assert_lt(
				_terrain.water_level_at(at.x, at.y) - _terrain.height_at(at.x, at.y),
				WADED,
				"a trilha %d passa a vau: %s" % [home.number, at]
			)
			assert_true(_terrain.is_road_at(at.x, at.y), "a trilha %d é livre" % home.number)


func test_a_village_is_raised_near_and_gone_far() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var all: Almosteads = Almosteads.new(_terrain.height_at, null, hero)

	add_child_autofree(all)
	all.set_process(false)

	for home in AlmosteadGround.homes():
		all.look_around(home.at + Vector2(100.0, 0.0))
		assert_eq(all.raised().size(), 1)

		var village: Almostead = all.raised()[0]

		assert_eq(village.home, home)
		assert_eq(village.find_children("Chest*", "", false, false).size(), 1)
		assert_true(village.chest.loot.has(&"chain_iron"), "o ferro da Corrente é o que os acorda")

		await wait_physics_frames(2)
		assert_eq(_blocked_on_trail(village), [] as Array[Vector2], "a trilha chega ao poço")

		all.look_around(home.at + Vector2(Almosteads.SLEEP + 10.0, 0.0))
		assert_eq(all.raised().size(), 0)
		await wait_physics_frames(1)


func test_who_lives_there_stays_there() -> void:
	var all: Almosteads = Almosteads.new(_terrain.height_at, null, autofree(Node3D.new()))
	var pens: Array[CreaturePen] = all.beast_pens(_terrain.height_at)

	add_child_autofree(all)
	assert_eq(pens.size(), AlmosteadGround.homes().size() * 2)

	for pen in pens:
		for spot in pen.spots:
			assert_true(pen.area.has_point(spot), "%s nasce dentro" % pen.name)

		if pen.species == Creature.Species.SLIME_BRUTE:
			assert_eq(pen.spots.size(), pen.facings.size())
			assert_gt(pen.spots.size(), 2, "uma comunidade")


func _from_towns(at: Vector2) -> float:
	var nearest: float = INF

	for zone in OpenWorld._safe_towns(0, WildsClearing.hub_default()):
		nearest = minf(nearest, WildsPlace.distance_to_rect(zone.area, at.x, at.y))

	return nearest


func _from_posts(at: Vector2) -> float:
	var nearest: float = INF

	for post: Dictionary in _layout.posts:
		var away: float = at.distance_to(FloorLayout.spot_of(post))

		nearest = minf(nearest, away - float(post["size"]) * 0.5)

	return nearest


## O corpo do herói cabe da mata ao poço?
func _blocked_on_trail(village: Almostead) -> Array[Vector2]:
	var space: PhysicsDirectSpaceState3D = village.get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	var found: Array[Vector2] = []

	body.radius = 0.4
	body.height = 1.7
	query.shape = body

	for step in range(8, int(village.home.trail)):
		var at: Vector2 = Vector2(village.home.sway(step), step)

		query.transform = Transform3D(Basis(), village.to_global(village.spot(at)) + Vector3.UP)

		if not space.intersect_shape(query, 1).is_empty():
			found.append(at)

	return found
