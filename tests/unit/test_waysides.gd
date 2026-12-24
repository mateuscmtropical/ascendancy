extends GutTest
## A beira das estradas do andar 1: sempre há o que ver a menos de poucas centenas de metros, cada
## lugar cabe no chão dele sem entrar na pista, na água nem num lugar do plano, e tudo se monta.

## A volta pelas estradas: um ponto a cada tantos metros, e até onde a vista tem de achar algo.
const WALK_STEP: float = 250.0
const SIGHT: float = 420.0
const SEEN_SHARE: float = 0.93

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func test_every_stretch_of_road_has_something_to_go_and_see() -> void:
	var seen: int = 0
	var bare: Array[Vector2] = []

	for road in _terrain.clearing.trails.roads:
		var left: float = WALK_STEP
		var points: PackedVector2Array = road["points"]

		for index in points.size() - 1:
			left -= points[index].distance_to(points[index + 1])

			if left <= 0.0:
				left = WALK_STEP

				if _has_a_sight(points[index]):
					seen += 1
				else:
					bare.append(points[index].round())

	assert_gt(seen, int((seen + bare.size()) * SEEN_SHARE), "bare: %s" % str(bare))


func test_each_stands_dry_and_flat_off_the_road_and_clear_of_the_plan() -> void:
	assert_gt(WaysidePlan.spots().size(), 60)

	for place in WaysidePlan.spots():
		var room: float = WaysidePlan.ROOM[place.kind]
		var level: float = _terrain.height_at(place.at.x, place.at.y)
		var what: String = "%s %d %s" % [place.kind, place.number, place.at]

		assert_gt(_terrain.clearing.trails.edge_at(place.at.x, place.at.y), room - 0.5, what)
		assert_false(_terrain._is_kept(place.at.x, place.at.y, room), what)

		for step in 8:
			var edge: Vector2 = place.at + Vector2.from_angle(TAU * step / 8.0) * room

			assert_false(_terrain.is_water_at(edge.x, edge.y), what)
			assert_lt(absf(_terrain.height_at(edge.x, edge.y) - level), room * 0.2 + 0.5, what)


func test_nothing_of_the_forest_grows_in_them() -> void:
	var place: WaysidePlan.Spot = WaysidePlan.spots()[0]

	assert_true(_terrain.is_road_at(place.at.x, place.at.y))
	assert_true(WaysidePlan.is_kept(place.at.x + WaysidePlan.ROOM[place.kind], place.at.y, 1.0))
	assert_false(WaysidePlan.is_kept(place.at.x + 40.0, place.at.y, 1.0))


func test_every_kind_is_raised_with_its_people_words_and_chest() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var done: Array[StringName] = []

	for place in WaysidePlan.spots():
		if place.kind in done:
			continue

		var wayside: Wayside = Wayside.new(place, _terrain.height_at, null, hero)

		done.append(place.kind)
		add_child_autofree(wayside)
		hero.global_position = wayside.global_position
		assert_gt(wayside.find_children("*", "MeshInstance3D", true, false).size(), 0)
		assert_eq(wayside.chest != null, WaysideRecipes.CHEST_AT.has(place.kind), place.kind)
		assert_eq(
			wayside.stone != null,
			WaysideRecipes.READ_AT.has(place.kind) or place.kind == &"shelter",
			place.kind
		)

		if wayside.folk != null:
			wayside.folk.look_around()
			await wait_process_frames(6)
			assert_eq(
				wayside.folk.members().size(), WaysideRecipes.PEOPLE[place.kind].size(), place.kind
			)

	assert_eq(done.size(), WaysideRecipes.PIECES.size(), "every kind has its place on the floor")


func test_no_two_of_a_kind_say_the_same() -> void:
	var counts: Dictionary[StringName, int] = {}

	for place in WaysidePlan.spots():
		counts[place.kind] = counts.get(place.kind, 0) + 1

	for kind in WaysideRecipes.WORDS:
		assert_true(counts.get(kind, 0) <= WaysideRecipes.WORDS[kind].size(), "%s" % kind)


func test_they_come_with_the_hero_and_go_behind_him() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var waysides: Waysides = Waysides.new(_terrain.height_at, null, hero)
	var place: WaysidePlan.Spot = WaysidePlan.spots()[0]

	add_child_autofree(waysides)
	waysides.set_process(false)

	for _look in 12:
		waysides.look_around(place.at)

	assert_true(waysides.is_settled(place.at))
	assert_true(waysides.raised().any(func(it: Wayside) -> bool: return it.spot_plan == place))
	waysides.look_around(place.at + Vector2(9000.0, 9000.0))
	assert_eq(waysides.raised().size(), 0)


func test_the_shelters_arms_point_to_the_nearest_places() -> void:
	var words: String = WaysideRecipes.arms_at(Vector2(3170.0, 1390.0))

	assert_string_starts_with(words, "Eastwater  1.0 km S")
	assert_eq(words.split("\n").size(), WaysideRecipes.SHOWN_NAMES)
	assert_eq(WaysideRecipes.heading(Vector2(0.0, -5.0)), "N")


func test_the_drovers_beasts_stay_inside_the_hurdles() -> void:
	var waysides: Waysides = autofree(Waysides.new(_terrain.height_at, null, null))
	var pens: Array[CreaturePen] = waysides.beast_pens(_terrain.height_at)

	assert_gt(pens.size(), 0)

	for pen in pens:
		for spot in pen.spots:
			assert_true(pen.area.has_point(spot))


## Um lugar do plano, da beira da estrada ou a parada, à vista dali.
func _has_a_sight(here: Vector2) -> bool:
	if _terrain._is_kept(here.x, here.y, SIGHT):
		return true

	if WaysidePlan.spots().any(
		func(place: WaysidePlan.Spot) -> bool: return place.at.distance_to(here) < SIGHT
	):
		return true

	return _terrain.clearing.pads.places.any(
		func(place: WildsPlace) -> bool: return place.distance_to_core(here.x, here.y) < SIGHT
	)
