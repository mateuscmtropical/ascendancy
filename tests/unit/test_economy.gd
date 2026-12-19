extends GutTest
## As contas da economia (docs/review/economia_referencias.md): o jogador começa com moedas,
## compra pelo valor e vende pela metade, nunca a cópia equipada; o que o bicho deixa entra pela
## coleta (com o aviso na tela); comida e poção enchem as barras pelo Vitals e se gastam.

var _inventory: Inventory
var _vitals: Vitals
var _picked: Array = []


func before_each() -> void:
	_vitals = Vitals.new()
	_vitals.max_by_pool = {Vitals.Pool.HEALTH: 200.0, Vitals.Pool.MANA: 100.0}
	add_child_autofree(_vitals)
	_inventory = Inventory.new()
	_inventory.vitals = _vitals
	add_child_autofree(_inventory)
	_picked.clear()


func test_it_starts_with_coins() -> void:
	assert_eq(_inventory.coins, 50)


func test_buying_pays_the_price_and_fills_the_bag() -> void:
	assert_true(_inventory.buy(&"bread", ItemCatalog.buy_price(&"bread")))
	assert_eq(_inventory.coins, 42)
	assert_eq(_inventory.count_of(&"bread"), 1)


func test_buying_without_enough_coins_changes_nothing() -> void:
	assert_false(_inventory.buy(&"lanca", ItemCatalog.buy_price(&"lanca")))
	assert_eq(_inventory.coins, 50)
	assert_eq(_inventory.count_of(&"lanca"), 0)


func test_selling_pays_half_the_value_rounded_down() -> void:
	_inventory.add_item(&"boar_tusk", 2)

	assert_eq(ItemCatalog.sell_price(&"boar_tusk"), 6)
	assert_eq(ItemCatalog.sell_price(&"lanca"), 60)
	assert_true(_inventory.sell(&"boar_tusk", ItemCatalog.sell_price(&"boar_tusk")))
	assert_eq(_inventory.coins, 56)
	assert_eq(_inventory.count_of(&"boar_tusk"), 1)


func test_the_equipped_copy_is_not_for_sale_but_a_spare_one_is() -> void:
	assert_true(_inventory.is_equipped(&"espada_curta"))
	assert_eq(_inventory.sellable_count(&"espada_curta"), 0)
	assert_false(_inventory.sell(&"espada_curta", 40), "a espada na mão fica")

	_inventory.add_item(&"espada_curta", 1)

	assert_true(_inventory.sell(&"espada_curta", 40), "a do bandido vai")
	assert_eq(_inventory.coins, 90)
	assert_true(_inventory.is_equipped(&"espada_curta"), "e a da mão continua equipada")


func test_every_item_has_a_price_a_model_and_every_loot_is_sellable() -> void:
	for item in ItemCatalog.ITEMS:
		assert_gt(ItemCatalog.buy_price(item), 0, item)
		assert_true(ResourceLoader.exists(ItemCatalog.ITEMS[item]["model"]), item)

	for species in CreatureLoot.LOOT_BY_SPECIES:
		assert_gt(ItemCatalog.sell_price(CreatureLoot.LOOT_BY_SPECIES[species]), 0)


func test_a_pickup_fills_the_bag_and_tells_the_screen() -> void:
	_inventory.item_picked_up.connect(_on_picked_up)
	_inventory.pick_up(&"wolf_pelt", 1)

	assert_eq(_inventory.count_of(&"wolf_pelt"), 1)
	assert_eq(_picked, [[&"wolf_pelt", 1]])


func test_a_creature_killed_by_the_player_drops_its_material_with_the_notice() -> void:
	var player: PlayerController = PlayerController.new()
	var boar: Creature = Creature.new()
	var lift: float = CreatureStats.BODY_BY_SPECIES[Creature.Species.BOAR].x

	boar.species = Creature.Species.BOAR
	boar.position = Vector3(40.0, 0.0, 0.0)
	boar.group = [boar]
	add_child_autofree(boar)
	_inventory.item_picked_up.connect(_on_picked_up)
	boar.take_world_impact(
		Impact.new(boar.global_position + Vector3.UP * lift, Vector3.FORWARD, 1.0, 999.0), player
	)
	player.free()

	assert_eq(_picked[0], [&"boar_meat", 1], "a carne vai para a bolsa com o aviso")


func test_a_boar_killed_by_fire_leaves_its_meat_roasted() -> void:
	var player: PlayerController = PlayerController.new()
	var spell: ExplosionSpell = ExplosionSpell.new()
	var boar: Creature = Creature.new()
	var lift: float = CreatureStats.BODY_BY_SPECIES[Creature.Species.BOAR].x

	player.add_child(spell)
	boar.species = Creature.Species.BOAR
	boar.position = Vector3(40.0, 0.0, 0.0)
	boar.group = [boar]
	add_child_autofree(boar)
	boar.take_world_impact(
		Impact.new(boar.global_position + Vector3.UP * lift, Vector3.FORWARD, 1.0, 999.0), spell
	)
	player.free()

	assert_eq(_inventory.count_of(&"roasted_boar_meat"), 1)
	assert_eq(_inventory.count_of(&"boar_meat"), 0)


func test_a_potion_heals_through_vitals_up_to_the_maximum_and_is_used_up() -> void:
	_inventory.add_item(&"health_potion", 1)
	_vitals.take_damage(150.0)
	_inventory.use_item(&"health_potion")

	assert_almost_eq(_vitals.value(Vitals.Pool.HEALTH), 170.0, 0.01)
	assert_eq(_inventory.count_of(&"health_potion"), 0)

	_inventory.add_item(&"roast_meat", 1)
	_inventory.use_item(&"roast_meat")

	assert_almost_eq(_vitals.value(Vitals.Pool.HEALTH), 200.0, 0.01, "não passa do máximo")


func test_weapons_and_materials_are_not_eaten() -> void:
	_inventory.add_item(&"boar_tusk", 1)

	assert_false(_inventory.can_use(&"boar_tusk"))
	assert_false(_inventory.can_use(&"espada_curta"))
	assert_false(_inventory.can_use(&"bread"), "sem pão na bolsa")


func test_the_dead_are_not_healed() -> void:
	_vitals.take_damage(999.0)
	_vitals.restore(Vitals.Pool.HEALTH, 50.0)

	assert_eq(_vitals.value(Vitals.Pool.HEALTH), 0.0)


func _on_picked_up(item: StringName, count: int) -> void:
	_picked.append([item, count])
