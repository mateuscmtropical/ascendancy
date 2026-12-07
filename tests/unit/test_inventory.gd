extends GutTest
## O inventário: começa com a espada e o broquel, empilha o que os bichos deixam, ordena pela
## raridade (e ao contrário, pelo botão de qualidade); a tecla abre (pausa o jogo e solta o
## mouse), o cartão escolhido vai para o painel, o teclado anda pela grade e troca de aba, a aba
## vazia avisa e o Esc fecha.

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

	assert_eq(_screen.shown_name(), "Broquel de Tábuas")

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

	assert_string_contains(_screen.empty_text(), "Nenhum material")
	assert_eq(_screen.shown_name(), "", "sem item, sem painel")

	_inventory.add_item(&"boar_tusk", 1)

	assert_eq(_screen.empty_text(), "", "chegou um material, o aviso some")
	assert_eq(_screen.shown_name(), "Presa de Javali")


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

	assert_eq(_screen.tab, ItemCatalog.Tab.MATERIALS, "Tab troca de aba")
	assert_eq(_screen.chosen_item, &"boar_tusk")

	_press(InventoryScreen.PREVIOUS_TAB_ACTION)

	assert_eq(_screen.tab, ItemCatalog.Tab.WEAPONS, "Shift+Tab volta")


func _press(action: StringName) -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()


## Bicho novo sem saque no catálogo dava erro de script ao morrer (Creature._die).
func test_every_species_drops_an_item_of_the_catalog() -> void:
	for species in Creature.Species.values():
		assert_true(ItemCatalog.LOOT_BY_SPECIES.has(species), "saque de %s" % species)
		assert_true(ItemCatalog.ITEMS.has(ItemCatalog.LOOT_BY_SPECIES.get(species, &"")))
