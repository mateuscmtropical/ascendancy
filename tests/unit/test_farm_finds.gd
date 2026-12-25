extends GutTest
## O que se acha no meio da lavoura (WaysidePlan.FINDS): cada um no talhão que a história dele pede,
## com a cultura aberta em volta; o que se tira sai uma vez só e é lembrado; as abelhas deixam em
## paz quem anda e vão atrás de quem corre.

const WHERE: Dictionary[StringName, Array] = {
	&"bees": [FarmBelts.Crop.LAVENDER],
	&"rick_den": [FarmBelts.Crop.STUBBLE, FarmBelts.Crop.PALE, FarmBelts.Crop.WHEAT],
	&"kite_crow": [FarmBelts.Crop.FLAX],
	&"coat_crow": [FarmBelts.Crop.BARLEY],
	&"helm_post": [FarmBelts.Crop.POPPY, FarmBelts.Crop.PALE],
	&"last_tree": [FarmBelts.Crop.BURNT],
}

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func test_each_stands_in_the_crop_of_its_story_with_the_ground_open_round_it() -> void:
	var finds: Array[WaysidePlan.Spot] = _finds()

	assert_gt(finds.size(), 14)

	for find in finds:
		var room: float = WaysidePlan.ROOM[find.kind]
		var plot: Vector2 = FarmBelts.plot_at(find.at.x, find.at.y)
		var what: String = "%s %s" % [find.kind, find.at]

		assert_true(FarmBelts.is_kept(find.at.x, find.at.y, 0.0), what)
		assert_lt(plot.x, 0.0, "no crop on it: " + what)
		assert_gt(
			FarmBelts.plot_at(find.beside(0.0, -room - 1.0).x, find.beside(0.0, -room - 1.0).y).x,
			0.0,
			what
		)

		if WHERE.has(find.kind):
			assert_has(WHERE[find.kind], int(plot.y), what)


func test_a_find_does_not_move_the_words_of_the_places_before_it() -> void:
	var is_past_the_rest: bool = false
	var is_past_the_finds: bool = false

	for place in WaysidePlan.spots():
		if place.kind in WaysidePlan.FINDS:
			is_past_the_rest = true
			assert_false(is_past_the_finds, "%s %d" % [place.kind, place.number])
		elif is_past_the_rest:
			is_past_the_finds = true
			assert_true(WaysidePlan.is_single(place.kind), "%s %d" % [place.kind, place.number])


func test_what_is_hidden_comes_out_once_and_is_remembered() -> void:
	for kind: StringName in FieldCache.FOUND:
		var hero: CharacterBody3D = _hero_with_a_bag()
		var bag: Inventory = hero.get_node(^"Inventory")
		var cache: FieldCache = FieldCache.new(kind, 0)
		var again: FieldCache = FieldCache.new(kind, 0)

		var purse: int = bag.coins

		add_child_autofree(cache)
		add_child_autofree(again)
		hero.global_position = cache.global_position
		await wait_physics_frames(3)
		cache.switch.use()

		for item: StringName in cache.loot:
			assert_eq(bag.count_of(item), cache.loot[item], "%s %s" % [kind, item])

		assert_eq(bag.coins - purse, cache.coins, kind)
		assert_true(cache.words.visible, kind)
		assert_true(cache.is_open(), kind)
		again.recall(cache.taken())
		assert_true(again.is_open(), "found in another session: %s" % kind)
		again.restore()
		assert_false(again.is_open(), kind)
		cache.free()
		again.free()
		hero.free()


func test_each_of_a_kind_says_and_gives_its_own() -> void:
	var counts: Dictionary[StringName, int] = {}

	for find in _finds():
		counts[find.kind] = counts.get(find.kind, 0) + 1

	for kind: StringName in FieldCache.FOUND:
		assert_true(counts.get(kind, 0) <= FieldCache.FOUND[kind]["words"].size(), kind)

	assert_true(counts[&"bees"] <= FarmBees.SAID.size())


func test_the_pot_comes_up_from_the_ground() -> void:
	var cache: FieldCache = FieldCache.new(&"last_tree", 0)

	add_child_autofree(cache)
	assert_lt(cache._piece.position.y, -0.6, "buried")
	cache.switch.use()
	await wait_seconds(FieldCache.OPEN_SECONDS + 0.2)
	assert_gt(cache._piece.position.y, 0.0)


func test_the_bees_mind_who_runs_and_not_who_walks() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var place: Node3D = add_child_autofree(Node3D.new())
	var bees: FarmBees = FarmBees.new(hero, null)

	place.add_child(bees)
	bees.set_physics_process(false)

	for step in 20:
		hero.position = Vector3(-1.6 + step * 0.16, 0.0, 2.0)
		bees.watch(0.1)

	assert_false(bees.is_chasing(), "walking")

	for step in 4:
		hero.position.x += 0.52
		bees.watch(0.1)

	assert_true(bees.is_chasing(), "running")

	for step in 20:
		bees._fly(0.1)

	assert_lt(bees.global_position.distance_to(hero.position), FarmBees.STING_REACH + 0.2)
	hero.position = Vector3(60.0, 0.0, 0.0)

	for step in 60:
		bees._fly(0.1)

	assert_false(bees.is_chasing(), "far enough")
	assert_eq(bees.position, FarmBees.HOME_MIDDLE)


func test_the_bees_leave_who_travels_alone() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var place: Node3D = add_child_autofree(Node3D.new())
	var bees: FarmBees = FarmBees.new(hero, null)

	place.add_child(bees)
	bees.set_physics_process(false)
	hero.position = Vector3(900.0, 0.0, 0.0)
	bees.watch(0.1)
	hero.position = Vector3(1.0, 0.0, 1.0)
	bees.watch(0.1)
	assert_false(bees.is_chasing())


func test_honey_is_food() -> void:
	var card: Dictionary = GearRoll.info_of(&"honey")

	assert_gt(float(card["restores"][Vitals.Pool.HEALTH]), 0.0)
	assert_true(ResourceLoader.exists(card["model"]))


func _finds() -> Array[WaysidePlan.Spot]:
	return WaysidePlan.spots().filter(
		func(place: WaysidePlan.Spot) -> bool: return place.kind in WaysidePlan.FINDS
	)


func _hero_with_a_bag() -> CharacterBody3D:
	var hero: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var bag: Inventory = Inventory.new()

	shape.shape = CapsuleShape3D.new()
	bag.name = "Inventory"
	hero.collision_layer = DungeonSwitch.PLAYER_LAYER
	hero.add_child(shape)
	hero.add_child(bag)
	add_child(hero)

	return hero
