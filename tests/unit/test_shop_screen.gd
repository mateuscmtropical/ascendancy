extends GutTest
## A loja da praça: abre pausando o jogo na vitrine do lojista, compra e vende pelo Inventory
## (o saldo e o botão acompanham), a aba Sell não mostra a cópia equipada, E não abre o inventário
## por cima, Esc fecha e despausa; cada lojista tem as cinco falas e está no hub.

const HUB_SCENE_PATH: String = "res://features/hub/hub.tscn"

var _inventory: Inventory
var _inventory_screen: InventoryScreen
var _screen: ShopScreen


func before_each() -> void:
	_inventory = Inventory.new()
	add_child_autofree(_inventory)
	_inventory_screen = InventoryScreen.new()
	_inventory_screen.inventory = _inventory
	add_child_autofree(_inventory_screen)
	_screen = ShopScreen.new()
	add_child_autofree(_screen)


func after_each() -> void:
	_screen.close()
	_inventory_screen.set_open(false)
	get_tree().paused = false


func test_it_opens_paused_on_the_keepers_stock() -> void:
	_screen.open_shop(ShopCatalog.Shop.SMITH)

	assert_true(_screen.visible)
	assert_true(get_tree().paused, "o jogo para atrás, como no inventário")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE)
	assert_eq(_screen.mode, ShopScreen.Mode.BUY)
	assert_eq(_screen.shown_items(), ShopCatalog.stock_of(ShopCatalog.Shop.SMITH))
	assert_eq(_screen.coins_text(), "50 coins")


func test_the_smith_who_learnt_it_tempers_a_weapon_with_chain_iron() -> void:
	var kept_path: String = BossLedger.path

	BossLedger.path = "user://test_shop_temper.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BossLedger.path))
	_screen.open_shop(ShopCatalog.Shop.SMITH)
	assert_false(_screen._tab_buttons[ShopScreen.Mode.TEMPER].visible, "not before the quest")
	_screen.close()
	Temper.learn()
	_inventory.add_item(Temper.IRON, 5)
	_inventory.add_coins(200)
	_inventory.equip(&"espada_curta")
	_screen.open_shop(ShopCatalog.Shop.SMITH)
	assert_true(_screen._tab_buttons[ShopScreen.Mode.TEMPER].visible)
	_screen.show_mode(ShopScreen.Mode.TEMPER)
	assert_eq(_screen.shown_items(), [&"espada_curta"] as Array[StringName], "no shield")
	assert_eq(_screen.action_text(), "Temper  ·  2 iron + 60 coins")
	_screen.act_on(&"espada_curta+1")
	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND), &"espada_curta+1")
	assert_eq(_inventory.count_of(&"espada_curta"), 0)
	assert_eq(_inventory.count_of(Temper.IRON), 3)
	assert_eq(_inventory.coins, 190)
	assert_eq(ItemCatalog.info(&"espada_curta+1")["name"], "Worn Shortsword +1")
	assert_gt(WieldedWeapon.of(&"espada_curta+1").power, WieldedWeapon.of(&"espada_curta").power)
	assert_true(ShopCatalog.buys(ShopCatalog.Shop.SMITH, &"espada_curta+1"))

	assert_true(_screen.temper(_screen.chosen_item), "straight on to the next")
	assert_false(_screen.temper(_screen.chosen_item), "no iron left")
	assert_eq(_inventory.count_of(&"espada_curta+2"), 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BossLedger.path))
	BossLedger.path = kept_path


func test_buying_takes_coins_and_updates_the_balance() -> void:
	_screen.open_shop(ShopCatalog.Shop.GENERAL)
	_screen.choose(&"bread")

	assert_eq(_screen.action_text(), "Buy  ·  1 × 8 = 8 coins")

	_screen.act_on(&"bread")

	assert_eq(_inventory.count_of(&"bread"), 1)
	assert_eq(_screen.coins_text(), "42 coins")
	assert_eq(_inventory_screen.coins_text(), "42 coins", "o inventário mostra o mesmo dinheiro")


func test_a_purchase_too_dear_is_refused() -> void:
	_screen.open_shop(ShopCatalog.Shop.SMITH)

	assert_false(_screen.buy(&"lanca"), "a lança custa 120")
	assert_eq(_inventory.coins, 50)


func test_the_sell_tab_lists_spares_and_materials_but_not_the_equipped_copy() -> void:
	_inventory.add_item(&"wolf_pelt", 2)
	_screen.open_shop(ShopCatalog.Shop.TAILOR)
	_screen.show_mode(ShopScreen.Mode.SELL)

	assert_eq(_screen.shown_items(), [&"wolf_pelt"], "a espada e o broquel equipados ficam")

	_screen.act_on(&"wolf_pelt")

	assert_eq(_inventory.coins, 65, "a pele vale 30, a loja paga 15")
	assert_eq(_inventory.count_of(&"wolf_pelt"), 1)


func test_the_buy_tab_says_owned_and_not_equipped() -> void:
	_inventory.add_item(&"bread", 2)
	_screen.open_shop(ShopCatalog.Shop.GENERAL)

	assert_eq(_screen.card_tag_of(&"bread"), "Owned x2")
	assert_eq(_screen.card_tag_of(&"bandage"), "", "o que não tem fica sem faixa")

	_screen.act_on(&"bread")

	assert_eq(_screen.card_tag_of(&"bread"), "Owned x3", "comprar atualiza a faixa")


func test_an_equipped_item_reads_owned_in_the_buy_tab_and_equipped_in_the_sell_tab() -> void:
	_inventory.add_item(&"espada_curta", 1)
	_screen.open_shop(ShopCatalog.Shop.SMITH)

	assert_true(_inventory.is_equipped(&"espada_curta"))
	assert_eq(_screen.card_tag_of(&"espada_curta"), "Owned x2")

	_screen.show_mode(ShopScreen.Mode.SELL)

	assert_eq(_screen.card_tag_of(&"espada_curta"), "Equipped")


func test_the_inventory_key_does_not_open_over_the_shop_and_esc_closes_it() -> void:
	_screen.open_shop(ShopCatalog.Shop.MAGIC)
	_press(InventoryScreen.TOGGLE_ACTION)

	assert_false(_inventory_screen.visible, "E não abre o inventário por cima da loja")

	_press(&"toggle_menu")

	assert_false(_screen.visible, "o Esc fecha")
	assert_false(get_tree().paused, "e o jogo volta")


func test_tab_switches_between_buy_and_sell() -> void:
	_screen.open_shop(ShopCatalog.Shop.ALCHEMY)
	_press(ShopScreen.NEXT_TAB_ACTION)

	assert_eq(_screen.mode, ShopScreen.Mode.SELL)


func test_every_keeper_has_all_lines_and_stands_in_the_hub() -> void:
	var hub_text: String = FileAccess.get_file_as_string(HUB_SCENE_PATH)

	for shop in ShopCatalog.SHOPS:
		var keeper: String = ShopCatalog.SHOPS[shop]["keeper"]

		assert_true(
			hub_text.contains('name="%s"' % keeper) or ShopCatalog.SHOPS[shop].has("aboard"),
			str(shop)
		)
		_assert_all_lines(shop)


func test_every_item_on_sale_is_in_the_catalog() -> void:
	for shop in ShopCatalog.SHOPS:
		assert_true(ShopCatalog.stock_of(shop).all(_is_catalog_item), str(shop))


func _is_catalog_item(item: StringName) -> bool:
	return not ItemCatalog.info(item).is_empty()


func _assert_all_lines(shop: ShopCatalog.Shop) -> void:
	for line in ShopCatalog.LINE_NAMES:
		assert_not_null(ShopCatalog.voice_of(shop, line), "%s %s" % [shop, line])


func _press(action: StringName) -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
