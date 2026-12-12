extends GutTest
## Loja com quantidade e ofício: escolhe-se quantos levar (de 1 até o que as moedas pagam ou o que
## sobra fora da mão) e o botão mostra preço x quantidade = total; cada loja só compra o do ofício
## dela (o ferreiro a presa, a estalagem a carne) e todo item tem quem o compre. O javali deixa a
## carne, a presa às vezes e, morto no fogo, a carne já assada.

var _inventory: Inventory
var _screen: ShopScreen


func before_each() -> void:
	_inventory = Inventory.new()
	add_child_autofree(_inventory)
	_screen = ShopScreen.new()
	add_child_autofree(_screen)


func after_each() -> void:
	_screen.close()
	get_tree().paused = false


func test_buying_several_at_once_charges_unit_times_quantity() -> void:
	_screen.open_shop(ShopCatalog.Shop.GENERAL)
	_screen.choose(&"bread")
	_screen.set_quantity(3)

	assert_eq(_screen.action_text(), "Buy  ·  3 × 8 = 24 coins")

	_screen.act_on(&"bread")

	assert_eq(_inventory.count_of(&"bread"), 3)
	assert_eq(_inventory.coins, 50 - 24)
	assert_eq(_screen.quantity(), 1, "depois da compra volta a 1")
	_screen.set_quantity(99)
	assert_eq(_screen.quantity(), 26 / 8, "o Max segue as moedas que sobraram")


func test_the_quantity_never_passes_what_the_coins_pay() -> void:
	_screen.open_shop(ShopCatalog.Shop.GENERAL)
	_screen.choose(&"bread")
	_screen.set_quantity(99)

	assert_eq(_screen.quantity(), 50 / 8, "Max: seis pães com 50 moedas")

	_screen.set_quantity(0)

	assert_eq(_screen.quantity(), 1)


func test_selling_several_stops_at_what_is_owned() -> void:
	_inventory.add_item(&"wolf_pelt", 4)
	_screen.open_shop(ShopCatalog.Shop.TAILOR)
	_screen.show_mode(ShopScreen.Mode.SELL)
	_screen.choose(&"wolf_pelt")
	_screen.set_quantity(10)

	assert_eq(_screen.quantity(), 4)

	_screen.set_quantity(3)
	_screen.act_on(&"wolf_pelt")

	assert_eq(_inventory.count_of(&"wolf_pelt"), 1)
	assert_eq(_inventory.coins, 50 + 3 * ItemCatalog.sell_price(&"wolf_pelt"))
	assert_false(_inventory.sell(&"wolf_pelt", 1, 2), "não vende mais do que tem")


func test_each_shop_only_lists_what_it_buys() -> void:
	_inventory.add_item(&"boar_meat", 2)
	_inventory.add_item(&"wolf_pelt", 1)
	_inventory.add_item(&"boar_tusk", 1)
	_inventory.add_item(GearRoll.rolled(&"sobretudo_couro", 3, 0.5), 1)
	_screen.open_shop(ShopCatalog.Shop.INN)
	_screen.show_mode(ShopScreen.Mode.SELL)

	assert_eq(_screen.shown_items(), [&"boar_meat"], "a estalagem só compra comida")

	_screen.close()
	_screen.open_shop(ShopCatalog.Shop.SMITH)
	_screen.show_mode(ShopScreen.Mode.SELL)

	assert_true(_screen.shown_items().has(&"boar_tusk"), "o ferreiro compra a presa")
	assert_false(_screen.shown_items().has(&"wolf_pelt"))
	assert_true(ShopCatalog.buys(ShopCatalog.Shop.TAILOR, GearRoll.rolled(&"gibao", 5, 1.0)))


func test_every_item_has_a_trade_and_a_shop_that_buys_it() -> void:
	for item in ItemCatalog.ITEMS:
		assert_true(ShopCatalog.TRADE_BY_ITEM.has(item), item)
		assert_true(ShopCatalog.SHOPS.keys().any(ShopCatalog.buys.bind(item)), item)


func test_the_boar_leaves_meat_sometimes_a_tusk_and_roasted_meat_after_fire() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var tusks: int = 0

	rng.seed = 5

	for kill in range(1000):
		var drops: Array[StringName] = CreatureLoot.drops_of(Creature.Species.BOAR, rng, false)

		assert_eq(drops[0], &"boar_meat")
		tusks += drops.count(&"boar_tusk")

	assert_between(tusks, 100, 200, "a presa cai em cerca de 15% das mortes")
	assert_eq(CreatureLoot.drops_of(Creature.Species.BOAR, rng, true)[0], &"roasted_boar_meat")
	assert_eq(CreatureLoot.drops_of(Creature.Species.WOLF, rng, true)[0], &"wolf_pelt")
	assert_gt(
		ItemCatalog.restores_of(&"roasted_boar_meat")[Vitals.Pool.HEALTH],
		ItemCatalog.restores_of(&"boar_meat")[Vitals.Pool.HEALTH],
	)
	assert_gt(ItemCatalog.buy_price(&"roasted_boar_meat"), ItemCatalog.buy_price(&"boar_meat"))
