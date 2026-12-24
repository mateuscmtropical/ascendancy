extends GutTest
## The leader's house in a bandit camp: locked until the key of that camp's leader turns in it, with
## a chest inside that the hero cannot reach before; and the loot of the camp, searched once. Both
## come back with the restored world.

var _terrain: WildsTerrain
var _camps: Array[WildsPlace]
var _hero: CharacterBody3D
var _bag: Inventory


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	_camps = CampBands.camps_among(_terrain.clearing.pads.places)


func before_each() -> void:
	var solid: CollisionShape3D = CollisionShape3D.new()

	solid.shape = CapsuleShape3D.new()
	solid.position.y = 1.0
	_hero = CharacterBody3D.new()
	_hero.collision_layer = DungeonSwitch.PLAYER_LAYER
	_hero.add_child(solid)
	_bag = Inventory.new()
	_bag.name = "Inventory"
	_bag.add_to_group(Inventory.GROUP)
	_hero.add_child(_bag)
	add_child_autofree(_hero)


func test_the_house_stays_locked_without_the_key() -> void:
	for camp in _one_of_each():
		var house: CampHouse = await _house_of(camp)

		assert_true(await _is_doorway_shut(house), camp.name)
		house.lock.use()
		assert_false(house.is_open(), camp.name)
		assert_true(await _is_doorway_shut(house), camp.name)


func test_the_chest_is_out_of_reach_behind_the_wall_until_the_door_opens() -> void:
	for camp in _one_of_each():
		var house: CampHouse = await _house_of(camp)

		_hero.global_position = house.chest.global_position
		await wait_physics_frames(3)
		assert_false(house.chest.switch.is_in_reach(), camp.name)

		house.take_the_key(_leader_of(camp))
		house.lock.use()
		await wait_physics_frames(4)
		assert_true(house.chest.switch.is_in_reach(), camp.name)


func test_the_leader_leaves_the_key_and_it_opens_the_house() -> void:
	for camp in _one_of_each():
		var house: CampHouse = await _house_of(camp)

		house.take_the_key(_leader_of(camp))
		assert_eq(_bag.count_of(CampHouse.KEY), 1, camp.name)
		house.take_the_key(_leader_of(camp))
		assert_eq(_bag.count_of(CampHouse.KEY), 1, "one key is enough")

		house.lock.use()
		assert_true(house.is_open(), camp.name)
		assert_eq(_bag.count_of(CampHouse.KEY), 0, "the lock keeps it")
		await wait_seconds(CampHouse.OPEN_SECONDS + 0.2)
		assert_false(await _is_doorway_shut(house), "the hero walks in: " + camp.name)


func test_the_key_of_another_camp_does_not_turn() -> void:
	var house: CampHouse = await _house_of(_camps[0])

	house.take_the_key(_leader_of(_camps[1]))
	assert_eq(_bag.count_of(CampHouse.KEY), 0, "not his leader")

	_bag.add_item(CampHouse.KEY, 1)
	house.lock.use()
	assert_false(house.is_open())


func test_the_chest_gives_coins_and_gear_once() -> void:
	var house: CampHouse = await _house_of(_camps[0])
	var coins: int = _bag.coins

	house.take_the_key(_leader_of(_camps[0]))
	house.lock.use()
	_hero.global_position = house.chest.global_position
	await wait_physics_frames(4)
	house.chest.switch.use()

	assert_eq(_bag.coins, coins + house.chest.coins)

	for item in house.chest.loot:
		assert_false(ItemCatalog.info(item).is_empty(), item)
		assert_eq(_bag.count_of(item), house.chest.loot[item], item)


func test_the_door_goes_with_the_house_and_the_lock_stays_on_the_chest() -> void:
	var house: CampHouse = await _house_of(_camps[0])

	house.fall(house.part, Transform3D(Basis.IDENTITY, house.global_position))
	await wait_physics_frames(2)
	assert_false(house._leaves[0].visible)
	assert_eq(house.lock.position, house.chest.position)
	house.lock.use()
	assert_false(house.is_open(), "blowing the house up is not the key")

	house.restore()
	assert_true(house._leaves[0].visible)
	assert_ne(house.lock.position, house.chest.position)


func test_restoring_the_world_locks_it_again() -> void:
	var house: CampHouse = await _house_of(_camps[0])

	house.take_the_key(_leader_of(_camps[0]))
	house.lock.use()
	Destruction.restore_world(get_tree())
	await wait_physics_frames(3)

	assert_false(house.is_open())
	assert_true(await _is_doorway_shut(house))
	house.lock.use()
	assert_false(house.is_open(), "his leader is back")


func test_the_loot_of_the_camp_is_taken_once_and_comes_back_with_the_world() -> void:
	for camp in _camps:
		assert_gt(_piles_of(camp).size(), 2, camp.name)

	var pile: CampLoot = _piles_of(_camps[0])[0]
	var coins: int = _bag.coins

	add_child(pile)
	pile.use()
	assert_eq(_bag.coins, coins + pile.coins)
	assert_true(pile.is_used)

	for item in pile.loot:
		assert_false(ItemCatalog.info(item).is_empty(), item)
		assert_eq(_bag.count_of(item), pile.loot[item], item)

	pile.use()
	assert_eq(_bag.coins, coins + pile.coins, "nothing more")
	Destruction.restore_world(get_tree())
	pile.use()
	assert_eq(_bag.coins, coins + pile.coins * 2)


func test_what_does_not_fit_in_the_bag_waits_in_the_pile() -> void:
	var pile: CampLoot = _piles_of(_camps[0])[0]
	var item: StringName = pile.loot.keys()[0]
	var coins: int = _bag.coins

	_bag.add_item(item, Inventory.STACK_LIMIT)
	add_child(pile)
	pile.use()
	assert_false(pile.is_used, "there is still something in it")
	_bag.remove_item(item, 100)
	pile.use()
	assert_true(pile.is_used)
	assert_eq(_bag.count_of(item), Inventory.STACK_LIMIT - 100 + pile.loot[item])
	assert_eq(_bag.coins, coins + pile.coins, "the coins came only once")


## A camp with the lodge and the fort with the hall.
func _one_of_each() -> Array[WildsPlace]:
	return [
		_camps.filter(_is_of.bind(WildsPlace.Kind.CAMP))[0],
		_camps.filter(_is_of.bind(WildsPlace.Kind.STRONGHOLD))[0]
	]


static func _is_of(place: WildsPlace, kind: WildsPlace.Kind) -> bool:
	return place.kind == kind


func _leader_of(camp: WildsPlace) -> CreatureRings.Site:
	var bands: Array[CreatureRings.Site] = CampBands.bands_of(camp)

	return bands.filter(func(band: CreatureRings.Site) -> bool: return band.has_leader)[0]


## The house with the walls of its model around it.
func _house_of(camp: WildsPlace) -> CampHouse:
	var house: CampHouse = CampHouse.make(camp, _terrain.height_at)
	var walls: Node3D = load(WildsOutlawParts.SPECS[house.part]["model"]).instantiate()

	add_child_autofree(house)
	house.add_child(walls)
	_hero.global_position = house.global_position + Vector3.UP * 50.0
	await wait_physics_frames(3)

	return house


func _piles_of(camp: WildsPlace) -> Array[CampLoot]:
	var piles: Array[CampLoot] = CampLoot.all_of(camp, _terrain.height_at)

	piles.map(autofree)

	return piles


## Whether something stops a body on its way from the lock to the middle of the room.
func _is_doorway_shut(house: CampHouse) -> bool:
	var hinge: Vector3 = CampHouse.PLAN_BY_PART[house.part]["hinges"][0]
	var ball: SphereShape3D = SphereShape3D.new()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var from: Vector3 = house.to_global(hinge + Vector3(0.62, 1.1, 1.0))

	await wait_physics_frames(1)
	ball.radius = 0.3
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = house.to_global(hinge + Vector3(0.62, 1.1, -1.8)) - from

	return house.get_world_3d().direct_space_state.cast_motion(query)[0] < 1.0
