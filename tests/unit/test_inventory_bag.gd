extends GutTest
## The bag's order, marks and rules: the sort button steps through quality, type and name; a piece
## that came in is marked "New" until chosen; a piece not worn compares with the worn one; a stack
## says how many; a full tab refuses a new piece (TotK); a stack stops at the limit; a locked piece
## is neither dropped nor sold, and the keys lock and drop the chosen piece.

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


func test_the_sort_steps_through_quality_type_and_name() -> void:
	_inventory.add_item(&"wolf_pelt", 1)
	_inventory.add_item(&"boar_tusk", 1)
	_inventory.add_item(&"goblin_charm", 1)

	var by_name: Array[StringName] = _inventory.items_in(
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
	_inventory.add_item(&"clava", 1)

	assert_true(_inventory.marks.is_new(&"espada_longa"))
	assert_false(_inventory.marks.is_new(&"espada_curta"), "what the hero started with is not new")

	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.WEAPONS)

	var waiting: StringName = (
		&"clava" if _screen.chosen_item == &"espada_longa" else &"espada_longa"
	)

	assert_false(_screen.shows_new(_screen.chosen_item), "the card the bag opens on is seen")
	assert_true(_screen.shows_new(waiting), "the other new card carries the tag")

	_screen.choose(waiting)

	assert_false(_inventory.marks.is_new(waiting))
	assert_false(_screen.shows_new(waiting), "the chosen card drops the tag at once")


func test_a_piece_not_worn_compares_with_the_worn_one() -> void:
	_inventory.add_item(&"espada_longa", 1)
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.WEAPONS)
	_screen.choose(&"espada_longa")

	assert_string_contains(_screen.compare_text(), "Damage  50  »  60")

	_screen.choose(&"espada_curta")

	assert_eq(_screen.compare_text(), "", "the worn piece has nothing to compare with")


func test_a_stack_says_how_many_and_a_single_piece_says_nothing() -> void:
	assert_eq(ItemCard.name_text(&"bread", 28), "%s x28" % ItemCatalog.info(&"bread")["name"])
	assert_eq(ItemCard.count_text(28), "x28")
	assert_eq(ItemCard.count_text(1), "")


func test_a_full_apparel_tab_refuses_a_new_piece_but_a_kind_already_there_fits() -> void:
	var refused: Array[StringName] = []
	var places: int = Inventory.BAG_PLACES_BY_TAB[ItemCatalog.Tab.APPAREL]

	_inventory.pickup_refused.connect(func(item: StringName) -> void: refused.append(item))

	for index in places:
		_inventory.add_item(GearRoll.rolled(&"capuz", 1, index / float(places)), 1)

	assert_eq(_inventory.items_in(ItemCatalog.Tab.APPAREL).size(), places)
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
	_inventory.marks.toggle_lock(&"espada_longa")
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.WEAPONS)
	_screen.choose(&"espada_longa")
	_screen.drop_chosen()

	assert_true(_inventory.marks.is_locked(&"espada_longa"))
	assert_false(_inventory.sell(&"espada_longa", 10))
	assert_eq(_inventory.count_of(&"espada_longa"), 1)

	_inventory.marks.toggle_lock(&"espada_longa")
	_screen.drop_chosen()

	assert_eq(_inventory.count_of(&"espada_longa"), 0, "freed, it can go")
	assert_false(_inventory.marks.is_locked(&"espada_longa"), "the lock goes with the last one")


func test_what_the_hero_wears_is_not_thrown_away() -> void:
	var detail: InventoryDetail = _screen.find_children("*", "InventoryDetail", true, false)[0]

	_screen.set_open(true)
	_screen.show_place(ItemCatalog.Slot.MAIN_HAND)
	_press_key(InventoryScreen.DROP_KEY)

	assert_true(_inventory.is_equipped(&"espada_curta"))
	assert_string_contains(detail.amount_text(), "Unequip it first")

	_inventory.add_item(&"espada_curta", 1)
	_press_key(InventoryScreen.DROP_KEY)

	assert_eq(_inventory.count_of(&"espada_curta"), 1, "the spare one goes")
	assert_true(_inventory.is_equipped(&"espada_curta"))


func test_enter_or_a_double_click_eats_the_food() -> void:
	var enter: InputEventAction = InputEventAction.new()
	var double_click: InputEventMouseButton = InputEventMouseButton.new()

	enter.action = &"ui_accept"
	enter.pressed = true
	double_click.button_index = MOUSE_BUTTON_LEFT
	double_click.pressed = true
	double_click.double_click = true
	_inventory.vitals = add_child_autofree(Vitals.new())
	_inventory.add_item(&"bread", 3)
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.CONSUMABLES)
	_card(&"bread")._gui_input(enter)

	assert_eq(_inventory.count_of(&"bread"), 2, "Enter")

	_card(&"bread")._gui_input(double_click)

	assert_eq(_inventory.count_of(&"bread"), 1, "a double click")

	double_click.double_click = false
	_card(&"bread")._gui_input(double_click)

	assert_eq(_inventory.count_of(&"bread"), 1, "a single click only chooses")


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


func _card(item: StringName) -> ItemCard:
	return (_screen.get("_grid") as BagGrid).card_of(item)


func _press_key(key: Key) -> void:
	var press: InputEventKey = InputEventKey.new()

	press.physical_keycode = key
	press.pressed = true
	_screen._input(press)


func test_every_name_fits_its_card_whole_with_the_largest_count() -> void:
	var items: Array = (
		ItemCatalog.ITEMS.keys()
		+ GatheredItems.ITEMS.keys()
		+ BossPrizes.ITEMS.keys()
		+ Jewels.ITEMS.keys()
	)

	for item: StringName in items:
		var is_piece: bool = Inventory.BAG_PLACES_BY_TAB.has(ItemCatalog.info(item)["tab"])
		var card: ItemCard = ItemCard.new(item, 9 if is_piece else Inventory.STACK_LIMIT, null)
		var footer: Label = card.footer()
		var words: PackedStringArray = footer.text.split(" ")
		var font: Font = footer.get_theme_font(&"font")
		var widths: Array = Array(words).map(
			func(word: String) -> float:
				return (
					font
					. get_string_size(
						word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ItemCard.NAME_FONT_SIZE
					)
					. x
				)
		)

		add_child_autofree(card)

		assert_lt(widths.max(), footer.size.x, "%s: no word is cut" % footer.text)
		assert_lte(footer.get_line_count(), 2, footer.text)
		assert_lte(footer.get_minimum_size().y, ItemCard.FOOTER_HEIGHT, footer.text)


func test_grid_shows_exactly_one_outline_across_selection_and_pool_reuse() -> void:
	var grid: BagGrid = _screen._grid
	var swords: Array[StringName] = [&"espada_longa", &"clava", &"espada_curta"]
	var subset: Array[StringName] = [&"clava"]
	var reordered: Array[StringName] = [&"espada_curta", &"espada_longa", &"clava"]

	grid.fill(swords, _inventory)
	for selected: StringName in [&"clava", &"espada_longa", &"espada_longa", &"missing"]:
		grid.light(selected)
		for item in swords:
			assert_eq(grid.card_of(item).is_chosen(), item == selected)

	grid.light(&"clava")
	grid.fill(subset, _inventory)
	assert_false(grid.card_of(&"clava").is_chosen())
	grid.light(&"clava")
	grid.fill(reordered, _inventory)

	for item in reordered:
		assert_false(grid.card_of(item).is_chosen(), "reused and spare cards start without selection")

	grid.light(&"espada_longa")
	for item in reordered:
		assert_eq(grid.card_of(item).is_chosen(), item == &"espada_longa")
