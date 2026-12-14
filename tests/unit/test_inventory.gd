extends GutTest
## O inventário: começa com a espada e o broquel, empilha o que os bichos deixam, ordena pela
## raridade (e ao contrário, pelo botão de qualidade); a tecla abre (pausa o jogo e solta o
## mouse), o cartão escolhido vai para o painel, o teclado anda pela grade e troca de aba, a aba
## vazia avisa e o Esc fecha. As armas se equipam e desequipam (começam equipadas), uma por mão: o
## painel mostra o botão, o cartão a faixa "Equipped", e duplo clique ou Enter alternam.

var _inventory: Inventory
var _screen: InventoryScreen


func before_each() -> void:
	_inventory = Inventory.new()
	_screen = InventoryScreen.new()
	_screen.inventory = _inventory
	add_child_autofree(_inventory)
	add_child_autofree(_screen)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false


func test_it_starts_with_the_sword_and_the_buckler() -> void:
	assert_eq(_inventory.items_in(ItemCatalog.Tab.WEAPONS), [&"espada_curta", &"broquel"])
	assert_eq(_inventory.items_in(ItemCatalog.Tab.MATERIALS), [])


func test_loot_stacks_and_the_rarest_comes_first() -> void:
	_inventory.add_item(&"boar_tusk", 2)
	_inventory.add_item(&"goblin_charm", 1)
	_inventory.add_item(&"boar_tusk", 3)

	assert_eq(_inventory.count_of(&"boar_tusk"), 5)
	assert_eq(_inventory.items_in(ItemCatalog.Tab.MATERIALS), [&"goblin_charm", &"boar_tusk"])


func test_the_key_opens_it_paused_and_esc_closes_it() -> void:
	_press(InventoryScreen.TOGGLE_ACTION)

	assert_true(_screen.visible, "abre")
	assert_true(get_tree().paused, "o jogo para atrás")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "o mouse fica solto")

	_press(InventoryScreen.CLOSE_ACTION)

	assert_false(_screen.visible, "o Esc fecha")
	assert_false(get_tree().paused)


func test_a_chosen_card_shows_in_the_panel_and_loot_appears_while_open() -> void:
	_screen.set_open(true)
	_screen.choose(&"broquel")

	assert_eq(_screen.shown_name(), "Plank Buckler")

	_inventory.add_item(&"wolf_pelt", 1)
	_screen.show_tab(ItemCatalog.Tab.MATERIALS)

	assert_eq(_screen.chosen_item, &"wolf_pelt", "a aba de materiais mostra a pele que chegou")


func test_the_quality_sort_flips_the_order_and_keeps_the_chosen_item() -> void:
	_inventory.add_item(&"boar_tusk", 1)
	_inventory.add_item(&"goblin_charm", 1)
	_inventory.add_item(&"wolf_pelt", 1)
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.MATERIALS)

	assert_eq(_screen.shown_items(), [&"goblin_charm", &"wolf_pelt", &"boar_tusk"])

	_screen.choose(&"wolf_pelt")
	_screen.flip_sort()

	assert_eq(_screen.shown_items(), [&"boar_tusk", &"wolf_pelt", &"goblin_charm"])
	assert_eq(_screen.chosen_item, &"wolf_pelt", "a ordem muda, a escolha fica")


func test_equal_rarities_keep_the_catalog_order_both_ways() -> void:
	assert_eq(_inventory.items_in(ItemCatalog.Tab.WEAPONS, false), [&"espada_curta", &"broquel"])


func test_an_empty_tab_says_so_and_shows_no_panel() -> void:
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.MATERIALS)

	assert_string_contains(_screen.empty_text(), "No materials")
	assert_eq(_screen.shown_name(), "", "sem item, sem painel")

	_inventory.add_item(&"boar_tusk", 1)

	assert_eq(_screen.empty_text(), "", "chegou um material, o aviso some")
	assert_eq(_screen.shown_name(), "Boar Tusk")


func test_the_keyboard_walks_the_grid_and_switches_tabs() -> void:
	var focused: Control

	_inventory.add_item(&"boar_tusk", 1)
	_screen.set_open(true)
	focused = _screen.get_viewport().gui_get_focus_owner()

	assert_true(focused is ItemCard, "o cartão escolhido recebe o foco ao abrir")
	assert_eq((focused as ItemCard).item, &"espada_curta")

	await get_tree().process_frame
	_press(&"ui_right")

	assert_eq(_screen.chosen_item, &"broquel", "a seta anda para o cartão do lado e o escolhe")

	_press(InventoryScreen.NEXT_TAB_ACTION)

	assert_eq(
		_screen.tab, ItemCatalog.Tab.APPAREL, "Tab troca de aba (a roupa vem depois das armas)"
	)

	_press(InventoryScreen.NEXT_TAB_ACTION)

	assert_eq(_screen.tab, ItemCatalog.Tab.MATERIALS)
	assert_eq(_screen.chosen_item, &"boar_tusk")

	_press(InventoryScreen.PREVIOUS_TAB_ACTION)

	_press(InventoryScreen.PREVIOUS_TAB_ACTION)

	assert_eq(_screen.tab, ItemCatalog.Tab.WEAPONS, "Shift+Tab volta")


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


## Bicho novo sem saque no catálogo dava erro de script ao morrer (Creature._die).
func test_every_species_drops_an_item_of_the_catalog() -> void:
	for species in Creature.Species.values():
		assert_true(ItemCatalog.LOOT_BY_SPECIES.has(species), "saque de %s" % species)
		assert_true(ItemCatalog.ITEMS.has(ItemCatalog.LOOT_BY_SPECIES.get(species, &"")))


func test_the_sword_and_buckler_start_equipped_one_per_hand() -> void:
	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND), &"espada_curta")
	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.OFF_HAND), &"broquel")
	assert_true(_inventory.is_equipped(&"espada_curta"))
	assert_false(_inventory.is_equipped(&"boar_tusk"))


func test_unequip_and_equip_toggle_and_signal() -> void:
	var emitted: Array[bool] = []

	_inventory.equipment_changed.connect(emitted.append.bind(true))
	_inventory.unequip(&"espada_curta")

	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND), &"")
	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.OFF_HAND), &"broquel", "a outra mão fica")

	_inventory.toggle_equip(&"espada_curta")

	assert_true(_inventory.is_equipped(&"espada_curta"))
	assert_eq(emitted.size(), 2)

	_inventory.unequip(&"boar_tusk")
	_inventory.equip(&"boar_tusk")

	assert_eq(emitted.size(), 2, "o que não se equipa não muda nada")


func test_materials_and_missing_items_cannot_be_equipped() -> void:
	_inventory.add_item(&"boar_tusk", 1)

	assert_false(_inventory.can_equip(&"boar_tusk"))
	assert_false(_inventory.can_equip(&"lanca_inexistente"))


func test_the_detail_button_equips_and_unequips() -> void:
	var button: Button

	_screen.set_open(true)
	_screen.choose(&"espada_curta")
	button = _equip_button()

	assert_eq(button.text, "Unequip")

	button.pressed.emit()

	assert_false(_inventory.is_equipped(&"espada_curta"))
	assert_eq(_equip_button().text, "Equip", "o painel acompanha")
	assert_false(_card(&"espada_curta").equipped, "a faixa do cartão some")
	assert_true(_card(&"broquel").equipped)

	_equip_button().pressed.emit()

	assert_true(_inventory.is_equipped(&"espada_curta"))


func test_a_second_copy_still_fills_just_one_hand() -> void:
	_inventory.add_item(&"espada_curta", 1)
	_inventory.unequip(&"espada_curta")
	_inventory.equip(&"espada_curta")

	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND), &"espada_curta")
	assert_eq(_inventory.count_of(&"espada_curta"), 2)


func test_double_click_and_accept_toggle_a_weapon_card() -> void:
	var card: ItemCard

	_inventory.add_item(&"boar_tusk", 1)
	_screen.set_open(true)
	card = _card(&"broquel")
	card.equip_requested.emit(&"broquel")

	assert_false(_inventory.is_equipped(&"broquel"))

	card = _card(&"broquel")
	card._gui_input(_double_click())

	assert_true(_inventory.is_equipped(&"broquel"), "o duplo clique equipa de novo")

	_card(&"broquel")._gui_input(_accept())

	assert_false(_inventory.is_equipped(&"broquel"), "Enter desequipa")

	_screen.show_tab(ItemCatalog.Tab.MATERIALS)
	_card(&"boar_tusk")._gui_input(_double_click())

	assert_false(_inventory.is_equipped(&"boar_tusk"))


func _card(item: StringName) -> ItemCard:
	var cards: Array[Node] = _screen.find_children("*", "ItemCard", true, false)

	return cards.filter(_is_card_of.bind(item))[0]


func _is_card_of(card: ItemCard, item: StringName) -> bool:
	return card.item == item


func _equip_button() -> Button:
	var buttons: Array[Node] = _screen.find_children("*", "Button", true, false)

	return buttons.filter(_is_equip_button)[0]


func _is_equip_button(button: Button) -> bool:
	return button.text in ["Equip", "Unequip", "Use"]


func _double_click() -> InputEventMouseButton:
	var click: InputEventMouseButton = InputEventMouseButton.new()

	click.button_index = MOUSE_BUTTON_LEFT
	click.double_click = true
	click.pressed = true

	return click


func _accept() -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = ItemCard.EQUIP_ACTION
	press.pressed = true

	return press


func test_the_sort_steps_through_quality_type_and_name() -> void:
	_inventory.add_item(&"wolf_pelt", 1)
	_inventory.add_item(&"boar_tusk", 1)
	_inventory.add_item(&"goblin_charm", 1)

	var by_name: Array[StringName] = _inventory.items_ordered(
		ItemCatalog.Tab.MATERIALS, Inventory.Order.BY_NAME
	)
	var names: Array[String] = []

	for item in by_name:
		names.append(ItemCatalog.info(item)["name"])

	var sorted_names: Array[String] = names.duplicate()

	sorted_names.sort_custom(
		func(first: String, second: String) -> bool: return first.naturalnocasecmp_to(second) < 0
	)
	assert_eq(names, sorted_names)

	_screen.set_open(true)

	for step in Inventory.Order.size():
		_screen.flip_sort()

	assert_eq(_screen.order, Inventory.Order.RAREST_FIRST, "four presses come back to the start")


func test_a_new_piece_is_marked_until_it_is_chosen() -> void:
	_inventory.add_item(&"espada_longa", 1)

	assert_true(_inventory.is_new(&"espada_longa"))
	assert_false(_inventory.is_new(&"espada_curta"), "what the hero started with is not new")

	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.WEAPONS)
	_screen.choose(&"espada_longa")

	assert_false(_inventory.is_new(&"espada_longa"))


func test_a_piece_not_worn_compares_with_the_worn_one() -> void:
	_inventory.add_item(&"espada_longa", 1)
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.WEAPONS)
	_screen.choose(&"espada_longa")

	assert_string_contains(_screen.compare_text(), "Damage  50  »  60")

	_screen.choose(&"espada_curta")

	assert_eq(_screen.compare_text(), "", "the worn piece has nothing to compare with")


func test_a_stack_says_how_many_and_a_single_piece_says_nothing() -> void:
	assert_eq(ItemCard.count_text(28), "x28")
	assert_eq(ItemCard.count_text(1), "")


func test_a_full_apparel_tab_refuses_a_new_piece_but_a_kind_already_there_fits() -> void:
	var refused: Array[StringName] = []
	var places: int = Inventory.places_of(ItemCatalog.Tab.APPAREL)

	_inventory.pickup_refused.connect(func(item: StringName) -> void: refused.append(item))

	for index in places:
		_inventory.add_item(GearRoll.rolled(&"capuz", 1, index / float(places)), 1)

	assert_eq(_inventory.places_used(ItemCatalog.Tab.APPAREL), places)
	assert_false(_inventory.can_take(&"gibao", 1))

	_inventory.pick_up(&"gibao", 1)

	assert_eq(_inventory.count_of(&"gibao"), 0, "no place, it stays on the ground")
	assert_eq(refused, [&"gibao"] as Array[StringName])
	assert_true(_inventory.can_take(GearRoll.rolled(&"capuz", 1, 0.0), 1), "a kind already there")
	assert_eq(InventoryScreen.count_text(ItemCatalog.Tab.APPAREL, 20), "Apparel 20 / 20")


func test_a_stack_stops_at_the_limit() -> void:
	_inventory.add_item(&"wolf_pelt", Inventory.STACK_LIMIT - 1)

	assert_true(_inventory.can_take(&"wolf_pelt", 1))
	assert_false(_inventory.can_take(&"wolf_pelt", 2))
	assert_eq(InventoryScreen.count_text(ItemCatalog.Tab.MATERIALS, 1), "Materials 1")


func test_a_locked_piece_is_neither_dropped_nor_sold() -> void:
	_inventory.add_item(&"espada_longa", 1)
	_inventory.toggle_lock(&"espada_longa")

	assert_true(_inventory.is_locked(&"espada_longa"))
	assert_false(_inventory.discard(&"espada_longa"))
	assert_false(_inventory.sell(&"espada_longa", 10))
	assert_eq(_inventory.count_of(&"espada_longa"), 1)

	_inventory.toggle_lock(&"espada_longa")

	assert_true(_inventory.discard(&"espada_longa"), "freed, it can go")
	assert_eq(_inventory.count_of(&"espada_longa"), 0)


func test_the_keys_lock_and_drop_the_chosen_piece() -> void:
	_inventory.add_item(&"bread", 3)
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.CONSUMABLES)
	_screen.choose(&"bread")
	_press_key(InventoryScreen.DROP_KEY)

	assert_eq(_inventory.count_of(&"bread"), 2, "one thrown away")

	_press_key(InventoryScreen.LOCK_KEY)
	_press_key(InventoryScreen.DROP_KEY)

	assert_eq(_inventory.count_of(&"bread"), 2, "locked, it stays")


func _press_key(key: Key) -> void:
	var press: InputEventKey = InputEventKey.new()

	press.physical_keycode = key
	press.pressed = true
	_screen._input(press)

