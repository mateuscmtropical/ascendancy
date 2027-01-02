extends GutTest
## O herói de uma sessão para a outra (HeroKeeper, HeroLedger): a vila inteira é fechada e aberta de
## novo, e ele continua de onde estava, com tudo o que tinha.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const SAVE: String = "user://test_saved_hero.cfg"
## Campo aberto a oeste, longe da vila.
const FAR: Vector2 = Vector2(-900.0, 350.0)
const SWORD: StringName = &"espada_curta+2"
const NEAR: float = 1.0

var _kept_path: String


func before_each() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = SAVE
	_wipe()


func after_each() -> void:
	_wipe()
	BossLedger.path = _kept_path


func test_he_goes_on_from_where_he_was_with_all_he_had() -> void:
	var hub: Hub = await _open_game()
	var hero: PlayerController = hub.get_node(^"Player")
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var bag: Inventory = hero.get_node(^"Inventory")
	var ledger_time: float
	var home: Vector3
	var place: Vector3

	await hub._world.travel_to(FAR)
	await wait_physics_frames(20)
	combat.earn_xp(450.0)
	assert_true(combat.spend_points({HeroAttributes.Stat.STRENGTH: 1}))
	bag.add_coins(777)
	bag.add_item(SWORD, 1)
	bag.add_item(&"health_potion", 4)
	bag.equip(SWORD)
	bag.unequip(&"broquel")
	bag.marks.toggle_lock(SWORD)
	combat.vitals.take_damage(60.0)
	hub.set_time_of_day(0.7)

	var level: int = combat.level
	var coins: int = bag.coins
	var health: float = combat.vitals.value(Vitals.Pool.HEALTH)

	home = combat.home.origin
	place = hero.global_position
	ledger_time = hub._day_night.time_of_day()
	assert_gt(level, 1)
	assert_gt(Vector2(place.x, place.z).length(), 500.0)
	hub.free()

	hub = await _open_game(false)
	hero = hub.get_node(^"Player")
	combat = hero.get_node(^"PlayerCombat")
	bag = hero.get_node(^"Inventory")
	assert_false((hub.get_node(^"CharacterSelect") as CanvasLayer).visible, "straight to the game")
	assert_lt(hero.global_position.distance_to(place), NEAR)
	assert_true(hero.is_on_floor())
	assert_eq(hero.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(combat.level, level)
	assert_almost_eq(combat.xp, 150.0, 0.01)
	assert_eq(combat.unspent_points, level - 2)
	assert_eq(combat.attributes.level_of(HeroAttributes.Stat.STRENGTH), 11)
	assert_almost_eq(combat.vitals.value(Vitals.Pool.HEALTH), health, 8.0)
	assert_eq(combat.home.origin.snappedf(0.1), home.snappedf(0.1))
	assert_eq(bag.coins, coins, "no coins for the levels again")
	assert_eq(bag.count_of(&"health_potion"), 4)
	assert_eq(bag.equipped_in(ItemCatalog.Slot.MAIN_HAND), SWORD)
	assert_eq(bag.equipped_in(ItemCatalog.Slot.OFF_HAND), &"")
	assert_eq(bag.count_of(&"broquel"), 1)
	assert_true(bag.marks.is_locked(SWORD))
	assert_almost_eq(hub._day_night.time_of_day(), ledger_time, 0.02)
	hub.free()
	Screenless.forgive(get_errors())


func test_what_he_has_reaches_the_disk_by_itself() -> void:
	var hub: Hub = await _open_game()
	var bag: Inventory = hub.get_node(^"Player/Inventory")

	bag.add_coins(123)
	await wait_seconds(2.0)
	# Sem fechar o jogo: como quem o mata, ou a queda de luz.
	assert_eq(HeroLedger.read()[HeroLedger.BAG]["coins"], bag.coins)
	assert_false(FileAccess.file_exists(HeroLedger.file_path() + ".new"))
	hub.free()
	Screenless.forgive(get_errors())


func test_a_progress_from_before_begins_as_it_did() -> void:
	BossLedger.record(&"mini_east")

	var hub: Hub = await _open_game()
	var bag: Inventory = hub.get_node(^"Player/Inventory")

	assert_eq(bag.count_of(&"captains_warrant"), 1, "the prize comes back, as before")
	assert_eq(bag.coins, bag.starting_coins)
	assert_true(BossLedger.is_defeated(&"mini_east"))
	bag.sell(&"captains_warrant", 160)
	hub.free()

	hub = await _open_game(false)
	bag = hub.get_node(^"Player/Inventory")
	assert_eq(bag.count_of(&"captains_warrant"), 0, "sold is sold")
	assert_eq(bag.coins, bag.starting_coins + 160)
	hub.free()
	Screenless.forgive(get_errors())


func test_a_torn_file_is_set_aside_and_the_game_opens() -> void:
	var file: FileAccess = FileAccess.open(HeroLedger.file_path(), FileAccess.WRITE)

	file.store_string("[hero\nlevel=")
	file.close()
	assert_true(HeroLedger.read().is_empty())
	assert_engine_error_count(1, "the engine says it cannot read it")
	assert_true(FileAccess.file_exists(HeroLedger.file_path() + ".old"))
	assert_false(FileAccess.file_exists(HeroLedger.file_path()))


func test_a_newer_file_is_never_written_over() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.set_value(HeroLedger.FILE, "version", HeroLedger.VERSION + 1)
	assert_eq(file.save(HeroLedger.file_path()), OK)
	assert_true(HeroLedger.read().is_empty())
	assert_true(FileAccess.file_exists(HeroLedger.file_path() + ".old"))


func test_what_the_game_does_not_know_stays_out_of_the_bag() -> void:
	var bag: Inventory = add_child_autofree(Inventory.new())

	(
		KeptBag
		. bring_back(
			bag,
			{
				"coins": "many",
				"items": {"no_such_item": 2, "health_potion": 3, "broquel": -1, "elmo": "x"},
				"worn": {"NO_SUCH_SLOT": "health_potion", "MAIN_HAND": "no_such_item"},
			}
		)
	)
	assert_eq(bag.coins, 0)
	assert_eq(bag.count_of(&"health_potion"), 3)
	assert_eq(bag._counts.size(), 1)
	assert_eq(bag.equipped_in(ItemCatalog.Slot.MAIN_HAND), &"")


func test_in_a_fight_he_comes_back_to_where_it_was_calm() -> void:
	var hub: Hub = await _open_game()
	var hero: PlayerController = hub.get_node(^"Player")
	var keeper: HeroKeeper = hub.get_node(^"HeroKeeper")
	var hunter: Node3D = Node3D.new()
	var calm: Vector3 = hero.global_position

	keeper.keep(true)
	hub.add_child(hunter)
	(hero.get_node(^"PlayerCombat") as PlayerCombat).feel_fight(hunter)
	hero.global_position += Vector3(6.0, 0.0, 0.0)
	keeper.keep(true)
	assert_lt(
		(HeroLedger.read()[HeroLedger.HERO]["place"] as Vector3).distance_to(calm), NEAR, "calm"
	)
	hub.free()
	Screenless.forgive(get_errors())


func test_up_in_the_air_he_comes_back_on_the_ground_below() -> void:
	var hub: Hub = await _open_game()
	var hero: PlayerController = hub.get_node(^"Player")

	hero.process_mode = Node.PROCESS_MODE_DISABLED
	hero.global_position = Vector3(FAR.x, 300.0, FAR.y)
	hub.free()

	hub = await _open_game(false)
	hero = hub.get_node(^"Player")
	await wait_physics_frames(30)
	assert_true(hero.is_on_floor())
	assert_lt(Vector2(hero.global_position.x, hero.global_position.z).distance_to(FAR), 40.0)
	hub.free()
	Screenless.forgive(get_errors())


## Debaixo da terra, e não no morro em cima da caverna.
func test_inside_a_cave_he_comes_back_inside_it() -> void:
	var hub: Hub = await _open_game()
	var hero: PlayerController = hub.get_node(^"Player")
	var chest: Node3D = hub.get_node(^"OpenWorld/Boss3/Chest")
	var place: Vector3

	hero.process_mode = Node.PROCESS_MODE_DISABLED
	# O slime guarda a 4,6 m do baú pode acordar na espera e marcar combate (não é o que se testa).
	hub._world.creatures.process_mode = Node.PROCESS_MODE_DISABLED
	hub._world.start_at(chest.global_position)
	await wait_physics_frames(5)
	hero.global_position = chest.global_transform * Vector3(0.0, 0.4, 1.6)
	hero.process_mode = Node.PROCESS_MODE_INHERIT
	await wait_physics_frames(60)
	place = hero.global_position
	assert_true(hero.is_on_floor())
	assert_lt(place.y, hub._world.streamer.terrain.height_at(place.x, place.z) - 2.0, "below")
	hub.free()

	hub = await _open_game(false)
	hero = hub.get_node(^"Player")
	await wait_physics_frames(20)
	assert_lt(hero.global_position.distance_to(place), NEAR)
	assert_true(hero.is_on_floor())
	hub.free()
	Screenless.forgive(get_errors())


func test_the_coins_of_a_fall_wait_for_him() -> void:
	var hub: Hub = await _open_game()
	var hero: PlayerController = hub.get_node(^"Player")
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var spot: Vector3 = hero.global_position + Vector3(12.0, 0.0, 0.0)

	combat.stain = CoinStain.lay(hero, 345, spot)
	hub.free()

	hub = await _open_game(false)
	combat = hub.get_node(^"Player/PlayerCombat")
	assert_eq(combat.dropped_coins(), 345)
	assert_lt(combat.stain.global_position.distance_to(spot), NEAR)
	hub.free()
	Screenless.forgive(get_errors())


## Com as moedas guardadas, um baú que enchesse a cada sessão seria dinheiro sem fim.
func test_an_emptied_chest_stays_empty_until_the_world_is_restored() -> void:
	var hub: Hub = await _open_game()
	var bag: Inventory = hub.get_node(^"Player/Inventory")
	var chest: DungeonChest = hub._world.glasshaven.chest
	var coins: int

	chest._give_to(bag)
	coins = bag.coins
	assert_gt(chest.taken().size(), 0)
	hub.free()

	hub = await _open_game(false)
	bag = hub.get_node(^"Player/Inventory")
	chest = hub._world.glasshaven.chest
	assert_true(chest.is_open())
	chest._give_to(bag)
	assert_eq(bag.coins, coins)
	chest.restore()
	assert_false(chest.is_open())
	hub.free()

	hub = await _open_game(false)
	assert_false(hub._world.glasshaven.chest.is_open(), "restored, it is full again")
	hub.free()
	Screenless.forgive(get_errors())


func test_no_two_chests_of_the_floor_share_a_name() -> void:
	var hub: Hub = await _open_game()
	var seen: Dictionary[String, bool] = {}

	for chest: DungeonChest in get_tree().get_nodes_in_group(DungeonChest.GROUP):
		assert_false(seen.has(chest.key), "%s %s" % [chest.key, chest.get_path()])
		seen[chest.key] = true

	gut.p("%d chests" % seen.size())
	assert_gt(seen.size(), 10)
	hub.free()
	Screenless.forgive(get_errors())


func test_a_town_opened_by_a_tool_keeps_nothing() -> void:
	var hub: Hub = HUB_SCENE.instantiate()

	add_child(hub)
	hub.start_playing(CharacterSelect.Choice.MALE)
	await wait_physics_frames(3)
	hub.free()
	assert_false(FileAccess.file_exists(HeroLedger.file_path()))
	Screenless.forgive(get_errors())


## is_new: escolhe o corpo, como quem abre o jogo pela primeira vez.
func _open_game(is_new: bool = true) -> Hub:
	var hub: Hub = HUB_SCENE.instantiate()

	hub.keeps_progress = true
	add_child(hub)

	if is_new:
		hub.start_playing(CharacterSelect.Choice.FEMALE)

	await wait_physics_frames(10)

	return hub


func _wipe() -> void:
	for path: String in [SAVE, ExploredMap.file_path(), HeroLedger.file_path()]:
		for end: String in ["", ".old", ".new"]:
			if FileAccess.file_exists(path + end):
				DirAccess.remove_absolute(path + end)
