extends GutTest
## Necklaces and rings (Jewels), the rarity in words and no place for a cloak (the owner, 22/12:
## "não deveria ter um cloak... um colar e um anel... pra itens de boost... falta mostrar se é raro,
## comum, épico").

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const PLACES: Array[ItemCatalog.Slot] = [ItemCatalog.Slot.NECKLACE, ItemCatalog.Slot.RING]

var _player: PlayerController
var _inventory: Inventory
var _screen: InventoryScreen


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_inventory = _player.get_node("Inventory")
	_screen = _player.get_node("InventoryScreen")
	await wait_seconds(0.2)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false


func test_three_of_each_of_different_rarities_with_a_model_and_only_known_bonuses() -> void:
	var stats: Array = [ItemCatalog.Stat.HEALTH, ItemCatalog.Stat.STAMINA, ItemCatalog.Stat.DEFENSE]

	PLACES.map(_check_three_rarities)

	for item in Jewels.ITEMS:
		assert_true(ResourceLoader.exists(ItemCatalog.info(item)["model"]), item)
		assert_true(ItemCatalog.stats_of(item).keys().all(stats.has), item)
		assert_true(ShopCatalog.buys(ShopCatalog.Shop.MAGIC, item), item)


func test_a_ring_and_a_necklace_add_to_the_hero_and_show_nothing_on_him() -> void:
	var vitals: Vitals = _player.get_node("Vitals")
	var outfit: PlayerOutfit = _inventory.get_node("PlayerOutfit")
	var health: float = vitals.maximum(Vitals.Pool.HEALTH)
	var stamina: float = vitals.maximum(Vitals.Pool.STAMINA)

	_put_on(&"anel_rei")
	_put_on(&"colar_lago")

	assert_eq(vitals.maximum(Vitals.Pool.HEALTH), health + 80.0)
	assert_eq(vitals.maximum(Vitals.Pool.STAMINA), stamina + 20.0)
	assert_eq(vitals.defense, 20.0)
	assert_eq(outfit.worn_meshes(), [])

	_put_on(&"anel_corredor")

	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.RING), &"anel_corredor", "one ring")
	assert_eq(vitals.defense, 8.0)


func test_changing_and_taking_off_a_jewel_takes_its_bonuses_with_it() -> void:
	var bare: Array = _bars_and_defense()

	_put_on(&"anel_rei")

	assert_eq(_bars_and_defense(), [bare[0] + 40.0, bare[1] + 20.0, 12.0])

	_put_on(&"anel_corredor")

	assert_eq(_bars_and_defense(), [bare[0], bare[1] + 15.0, 0.0], "only the new ring")

	_put_on(&"colar_lago")

	assert_eq(_bars_and_defense(), [bare[0] + 40.0, bare[1] + 15.0, 8.0], "beside the necklace")

	_inventory.unequip(&"anel_corredor")

	assert_eq(_bars_and_defense(), [bare[0] + 40.0, bare[1], 8.0])

	_inventory.unequip(&"colar_lago")

	assert_eq(_bars_and_defense(), bare, "as he was")


## Review of 22/12: with the bag full the chest counted as used and the jewel was lost.
func test_what_does_not_fit_waits_in_the_chest_and_is_given_once() -> void:
	var places: int = Inventory.BAG_PLACES_BY_TAB[ItemCatalog.Tab.APPAREL]
	var chest: DungeonChest = DungeonChest.make(DungeonKit.of(Glasshaven.CHEST_KIT))
	var can_open: Callable = func() -> bool: return chest.switch.is_in_reach()

	chest.loot = {&"health_potion": 3, &"colar_lua": 1}
	chest.coins = 10
	range(places).map(
		func(roll: int) -> void: _inventory.add_item(GearRoll.rolled(&"capuz", 1, roll / 100.0), 1)
	)
	_player.set_physics_process(false)
	add_child_autofree(chest)
	chest.global_position = _player.global_position

	assert_eq(_inventory.items_in(ItemCatalog.Tab.APPAREL).size(), places)
	assert_true(await wait_until(can_open, 2.0))

	var potions: int = _inventory.count_of(&"health_potion")
	var coins: int = _inventory.coins

	chest.switch.use()

	assert_eq(_inventory.count_of(&"colar_lua"), 0, "no room")
	assert_eq(_inventory.count_of(&"health_potion"), potions + 3)
	assert_true(await wait_until(can_open, 5.0), "it shuts and can be opened again")

	_inventory.remove_item(GearRoll.rolled(&"capuz", 1, 0.0), 1)
	chest.switch.use()

	assert_eq(_inventory.count_of(&"colar_lua"), 1)
	assert_eq(_inventory.count_of(&"health_potion"), potions + 3, "not twice")
	assert_eq(_inventory.coins, coins + 10)

	await wait_seconds(DungeonChest.OPEN_SECONDS * 2.0 + DungeonChest.REFUSED_SECONDS + 0.3)

	assert_true(chest.is_open(), "empty, it stays open")
	assert_false(can_open.call())

	chest.restore()

	assert_true(can_open.call(), "Restore world fills it again")

	chest.switch.use()

	assert_eq(_inventory.count_of(&"colar_lua"), 2)


func test_every_jewel_can_be_found() -> void:
	var found: Array = ShopCatalog.stock_of(ShopCatalog.Shop.MAGIC)

	HallsDressing.CHESTS.map(func(one: Array) -> void: found.append_array(one[4].keys()))
	BossCatalog.BOSSES.keys().map(
		func(id: StringName) -> void: found.append_array(BossCatalog.rewards_of(id))
	)

	assert_eq(
		Jewels.ITEMS.keys().filter(func(item: StringName) -> bool: return item in found).size(), 6
	)


func test_the_chests_of_the_keep_hold_the_rare_ones_with_their_own_loot() -> void:
	var keep: DungeonKeep = autofree(DungeonKeep.make())
	var jewels: Array = Jewels.ITEMS.keys()
	var with_jewel: Array = keep.chests.filter(
		func(chest: DungeonChest) -> bool: return chest.loot.keys().any(jewels.has)
	)

	assert_eq(with_jewel.size(), 2)
	assert_true(with_jewel.all(func(chest: DungeonChest) -> bool: return chest.loot.size() > 1))


func test_no_cloak_is_left_to_wear_buy_or_find() -> void:
	assert_eq(
		ItemCatalog.SLOT_NAMES.values().filter(func(word: String) -> bool: return word == "Cloak"),
		[]
	)

	for item: StringName in [&"capa_viagem", &"capa_cavaleiro", &"capa_viagem~3~50"]:
		assert_eq(ItemCatalog.info(item), {}, item)

	assert_false(GearRoll.wearable_kinds().has(&"capa_viagem"))
	assert_false(ShopCatalog.stock_of(ShopCatalog.Shop.TAILOR).has(&"capa_viagem"))


func test_the_cape_comes_with_the_chest_piece() -> void:
	var sum: float = 0.0

	assert_eq(PlayerOutfit.pieces_of(_inventory), [] as Array[StringName])

	_put_on(GearRoll.rolled(&"gibao", 3, 0.5))

	assert_eq(PlayerOutfit.pieces_of(_inventory), [&"gibao", &"capa_viagem"] as Array[StringName])

	_put_on(&"peitoral_cavaleiro")
	sum = _inventory.total_stat(ItemCatalog.Stat.DEFENSE)

	assert_eq(
		PlayerOutfit.pieces_of(_inventory),
		[&"peitoral_cavaleiro", &"capa_cavaleiro"] as Array[StringName]
	)
	assert_eq(sum, 36.0, "24 of the plate and 12 of the cape")


func test_the_rarity_is_written_on_the_card_and_on_the_panel() -> void:
	_inventory.add_item(&"colar_lago", 1)
	_inventory.add_item(&"elmo_ferro", 1)
	_inventory.add_item(&"capuz", 1)
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.APPAREL)

	for row: Array in [[&"colar_lago", "Epic"], [&"elmo_ferro", "Rare"], [&"capuz", "Common"]]:
		_screen.choose(row[0])

		assert_eq(_word_in(_card(row[0])), row[1])
		assert_eq(_word_in(_screen.find_children("*", "InventoryDetail", true, false)[0]), row[1])


func test_five_stars_and_their_word_fit_in_a_card() -> void:
	var card: ItemCard = ItemCard.new(&"anel_rei", 1, null)
	var row: StarRow

	add_child_autofree(card)
	await wait_process_frames(2)
	row = card.find_children("*", "StarRow", true, false)[0]

	var word: Label = row.get_child(0)

	assert_eq(row.word(), "Legendary")
	assert_gt(word.position.x, 40.0)
	assert_lt(word.position.x + word.size.x, _edge_beside(row.position.y + row.size.y), "all of it")


## The bag did not know the jewels when it sorted pieces of the same rarity.
func test_jewels_sort_after_the_clothes_of_their_rarity() -> void:
	for item: StringName in [&"anel_vigia", &"colar_lua", &"elmo_ferro", &"anel_rei"]:
		_inventory.add_item(item, 1)

	assert_eq(
		_inventory.items_in(ItemCatalog.Tab.APPAREL),
		[&"anel_rei", &"elmo_ferro", &"colar_lua", &"anel_vigia"] as Array[StringName]
	)


## Where the art of the card ends at this height: its lower right corner is round.
func _edge_beside(height: float) -> float:
	var radius: float = ItemCard.ART_CORNER
	var art_bottom: float = ItemCard.CARD_SIZE.y - ItemCard.FOOTER_HEIGHT
	var rise: float = radius - (art_bottom - height)

	return ItemCard.CARD_SIZE.x - radius + sqrt(radius * radius - rise * rise)


func _check_three_rarities(place: ItemCatalog.Slot) -> void:
	var rarities: Dictionary[int, bool] = {}

	for item in _jewels_of(place):
		rarities[ItemCatalog.info(item)["rarity"]] = true

	assert_eq(_jewels_of(place).size(), 3)
	assert_eq(rarities.size(), 3)


func _jewels_of(place: ItemCatalog.Slot) -> Array:
	return Jewels.ITEMS.keys().filter(
		func(item: StringName) -> bool: return ItemCatalog.slot_of(item) == place
	)


func _card(item: StringName) -> ItemCard:
	var cards: Array = _screen.find_children("*", "ItemCard", true, false)

	return cards.filter(_is_card_of.bind(item))[0]


func _is_card_of(card: ItemCard, item: StringName) -> bool:
	return card.item == item and not card.is_queued_for_deletion()


## [most health, most stamina, defense] of the hero now.
func _bars_and_defense() -> Array:
	var vitals: Vitals = _player.get_node("Vitals")

	return [vitals.maximum(Vitals.Pool.HEALTH), vitals.maximum(Vitals.Pool.STAMINA), vitals.defense]


func _word_in(shown: Node) -> String:
	return (shown.find_children("*", "StarRow", true, false)[0] as StarRow).word()


func _put_on(item: StringName) -> void:
	_inventory.add_item(item, 1)
	_inventory.equip(item)
