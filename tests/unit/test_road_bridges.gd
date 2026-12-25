extends GutTest
## As pontes pequenas das estradas (RoadBridges). A volta a pé achou cinco rios que cortavam a
## estrada num rego de três metros de parede: o herói descia e não saía. Aqui se anda por cima, por
## baixo corre água, e quem cai tem por onde subir.

## O maior degrau num meio metro de caminho: acima disso o herói para.
const WALKABLE: float = 0.42
const HALF_STEP: float = 0.5
## Fundo que já não se passa a pé sem ponte (m por metro).
const GULLY: float = 0.86
## A água abaixo da beira a partir disto pede ponte; menos é vau.
const DRY_FEET: float = 1.6

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func test_each_deck_meets_the_road_at_both_ends() -> void:
	for bridge in RoadBridges.BRIDGES:
		var last: float = NAN

		for step in range(-44, 45):
			var spot: Vector2 = _at(bridge, step * HALF_STEP, 0.0)
			var foot: float = RoadBridges.footing(spot.x, spot.y, _terrain.height_at)

			if not is_nan(last):
				assert_lt(absf(foot - last), WALKABLE, "%s at %.1f" % [bridge["kind"], step * 0.5])

			last = foot


func test_the_river_runs_free_under_it_and_the_ground_stays_below() -> void:
	for bridge in RoadBridges.BRIDGES:
		var wet: int = 0

		for step in range(-11, 12):
			var along: float = step * HALF_STEP
			var spot: Vector2 = _at(bridge, along, 0.0)

			wet += int(_terrain.is_water_at(spot.x, spot.y))
			assert_lte(
				_terrain.road_share_at(spot.x, spot.y),
				RoadBridges.path_share(spot.x, spot.y),
				"no road painted on the bed"
			)
			assert_lt(
				_terrain.height_at(spot.x, spot.y),
				RoadBridges.deck_at(spot.x, spot.y) - 0.3,
				"%s at %.1f" % [bridge["kind"], along]
			)

		assert_gt(wet, 3, bridge["kind"])


func test_who_falls_in_walks_out_by_the_path() -> void:
	for bridge in RoadBridges.BRIDGES:
		var path: Array = bridge["path"]
		var last: float = NAN

		for index in path.size() - 1:
			var from: Vector3 = path[index]
			var to: Vector3 = path[index + 1]
			var count: int = ceili(Vector2(to.x - from.x, to.y - from.y).length() / HALF_STEP)

			for step in count:
				var here: Vector3 = from.lerp(to, float(step) / count)
				var spot: Vector2 = _at(bridge, here.x, here.y)
				var ground: float = _terrain.height_at(spot.x, spot.y)

				if not is_nan(last):
					assert_lt(absf(ground - last), WALKABLE, "%s %s" % [bridge["kind"], here])

				last = ground

		var end: Vector3 = path[-1]
		var foot: Vector2 = _at(bridge, end.x, end.y)
		assert_lt(_to_water(foot), 3.5, "%s ends at the water" % bridge["kind"])


func _to_water(foot: Vector2) -> float:
	for ring in 12:
		for turn in 12:
			var by: Vector2 = foot + Vector2.from_angle(TAU * turn / 12.0) * ring * 0.5

			if _terrain.is_water_at(by.x, by.y):
				return ring * 0.5

	return INF


## A regressão: nenhuma estrada volta a cair num rego fundo sem ponte.
func test_no_road_falls_into_a_gully() -> void:
	var stuck: Array[String] = []

	for line in RoadLine.all_of(_terrain.clearing.trails):
		if line.name == "Barrow Road" or line.name == "Woods Track":
			continue

		var travelled: float = 0.0

		while travelled < line.length:
			var spot: Vector2 = line.point_at(travelled)
			var water: float = _terrain.water_level_at(spot.x, spot.y)

			if _terrain.height_at(spot.x, spot.y) < water and _is_walled(line, travelled, water):
				if is_nan(
					RoadBridges.footing(
						spot.x, spot.y, func(_x: float, _z: float) -> float: return NAN
					)
				):
					stuck.append("%s %d" % [line.name, travelled])

				travelled += 20.0

			travelled += 2.0

	assert_eq(stuck, [] as Array[String])


func test_they_stand_by_the_road_with_their_own_make() -> void:
	var makes: Array[StringName] = []

	for bridge in RoadBridges.BRIDGES:
		var kind: StringName = bridge["kind"]

		assert_almost_eq((bridge["way"] as Vector2).length(), 1.0, 0.001, kind)
		assert_does_not_have(makes, kind)
		makes.append(kind)
		assert_true(WaysideRecipes.PIECES.has(kind) and FieldCache.FOUND.has(kind), kind)


func test_the_model_carries_the_feet_where_the_deck_says() -> void:
	for place in WaysidePlan.spots():
		if not RoadBridges.has(place.kind):
			continue

		var bridge: Dictionary = RoadBridges.of_kind(place.kind)
		var wayside: Wayside = Wayside.new(place, _terrain.height_at, null, null)

		add_child_autofree(wayside)
		await wait_physics_frames(2)

		var space: PhysicsDirectSpaceState3D = wayside.get_world_3d().direct_space_state

		for along: float in [-6.9, -6.0, -3.0, 0.0, 2.0, 4.5, 6.0, 6.8]:
			for aside: float in [-1.0, 0.0, 1.0]:
				var spot: Vector2 = _at(bridge, along, aside)
				var deck: float = RoadBridges.deck_at(spot.x, spot.y)
				var top: Vector3 = Vector3(spot.x, deck + 2.0, spot.y)
				var hit: Dictionary = space.intersect_ray(
					PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 4.0)
				)

				assert_almost_eq(
					hit.get("position", Vector3.INF).y,
					deck,
					0.12,
					"%s %.1f %.1f" % [place.kind, along, aside]
				)


func _is_walled(line: RoadLine, travelled: float, water: float) -> bool:
	for way: float in [-1.0, 1.0]:
		var last: float = NAN
		var steep: float = 0.0
		var high: float = 0.0

		for step in 9:
			var spot: Vector2 = line.point_at(travelled + way * step)
			var ground: float = _terrain.height_at(spot.x, spot.y)

			if not is_nan(last):
				steep = maxf(steep, ground - last)

			high = maxf(high, ground - water)
			last = ground

		if steep < GULLY or high < DRY_FEET:
			return false

	return true


static func _at(bridge: Dictionary, along: float, right: float) -> Vector2:
	var way: Vector2 = bridge["way"]

	return (bridge["middle"] as Vector2) + way * along + Vector2(-way.y, way.x) * right
