extends GutTest
## The places of the hero's body as filters of the bag (Elden Ring's equipment screen): clicking
## one, even empty, lights it and leaves in the grid only what goes in it; its tag, the place again
## or a tab brings everything back. A weapon goes in either hand, by its own button or by a double
## click with that hand's place lit, and is weighed against what that hand holds. Under the figure,
## the totals, with the load in a warning colour past the limit.

const RIGHT: ItemCatalog.Slot = ItemCatalog.Slot.MAIN_HAND
const LEFT: ItemCatalog.Slot = ItemCatalog.Slot.OFF_HAND
const HEAD: ItemCatalog.Slot = ItemCatalog.Slot.HEAD
const NONE: ItemCatalog.Slot = ItemCatalog.Slot.NONE
const SIDES: Array[Side] = [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]

var _inventory: Inventory
var _screen: InventoryScreen
var _doll: HeroDoll
var _detail: InventoryDetail


func before_each() -> void:
	WornGear.left_hand_takes_weapons = true
	_inventory = Inventory.new()
	_screen = InventoryScreen.new()
	_screen.inventory = _inventory
	add_child_autofree(_inventory)
	add_child_autofree(_screen)
	_doll = _screen.find_children("*", "HeroDoll", true, false)[0]
	_detail = _screen.find_children("*", "InventoryDetail", true, false)[0]

	for item: StringName in [&"adaga", &"capuz", &"elmo_ferro", &"gibao"]:
		_inventory.add_item(item, 1)

	_screen.set_open(true)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false
	WornGear.left_hand_takes_weapons = WornGear.LEFT_HAND_TAKES_WEAPONS


func test_an_empty_place_shows_only_what_goes_in_it_and_stays_lit() -> void:
	_click(HEAD)

	assert_eq(_screen.tab, ItemCatalog.Tab.APPAREL)
	assert_eq(_sorted(_screen.shown_items()), [&"capuz", &"elmo_ferro"])
	assert_eq(_screen.place_text(), "Head  ×")
	assert_eq(_doll.lit_place(), HEAD)

	_inventory.equip(&"capuz")

	assert_eq(_screen.shown_items().size(), 2, "equipping does not take the filter off")
	assert_eq(_doll.lit_place(), HEAD)


func test_the_place_again_its_tag_or_a_tab_brings_everything_back() -> void:
	var ways: Array[Callable] = [
		_click.bind(HEAD),
		func() -> void: (_screen.get("_place_tag") as Button).pressed.emit(),
		_screen.switch_tab.bind(ItemCatalog.Tab.APPAREL),
	]

	for way in ways:
		_click(HEAD)
		way.call()

		assert_eq(_sorted(_screen.shown_items()), [&"capuz", &"elmo_ferro", &"gibao"])
		assert_eq(_screen.place_text(), "")
		assert_eq(_doll.lit_place(), NONE)


func test_the_bag_opens_again_with_no_place_lit() -> void:
	_click(HEAD)
	_screen.set_open(false)
	_screen.set_open(true)

	assert_eq(_screen.place_text(), "")


func test_a_worn_place_opens_with_its_piece_chosen_and_a_bare_one_says_so() -> void:
	_inventory.equip(&"elmo_ferro")
	_click(HEAD)

	assert_eq(_screen.chosen_item, &"elmo_ferro")

	_click(ItemCatalog.Slot.NECKLACE)

	assert_eq(_screen.shown_items(), [] as Array[StringName])
	assert_eq(_screen.empty_text(), InventoryScreen.EMPTY_PLACE_TEXT)
	assert_eq(_screen.shown_name(), "")


func test_the_shield_goes_only_in_the_left_hand_and_a_weapon_in_both() -> void:
	_click(RIGHT)

	assert_eq(_sorted(_screen.shown_items()), [&"adaga", &"espada_curta"])

	_click(LEFT)

	assert_eq(_sorted(_screen.shown_items()), [&"adaga", &"broquel", &"espada_curta"])


func test_a_double_click_equips_in_the_place_lit_or_in_the_right_hand() -> void:
	_click(LEFT)
	_card(&"adaga").equip_requested.emit(&"adaga")

	assert_eq(_inventory.equipped_in(LEFT), &"adaga")
	assert_eq(_inventory.equipped_in(RIGHT), &"espada_curta", "the other hand keeps its own")

	_card(&"adaga").equip_requested.emit(&"adaga")

	assert_eq(_inventory.equipped_in(LEFT), &"", "again takes it off")

	_screen.show_tab(ItemCatalog.Tab.WEAPONS)
	_card(&"adaga").equip_requested.emit(&"adaga")

	assert_eq(_inventory.equipped_in(RIGHT), &"adaga")


func test_a_weapon_has_a_button_for_each_hand_and_the_rest_just_one() -> void:
	_screen.choose(&"adaga")

	assert_eq(_detail.hand_texts(), ["Equip left hand", "Equip right hand"])
	assert_eq(_detail.action_text(), "")

	_detail.hand_button(LEFT).pressed.emit()

	assert_eq(_inventory.equipped_in(LEFT), &"adaga")
	assert_eq(_detail.hand_texts(), ["Unequip left hand", "Equip right hand"])

	_detail.hand_button(RIGHT).pressed.emit()

	assert_eq(_inventory.equipped_in(RIGHT), &"adaga", "the only copy changes hands")
	assert_eq(_inventory.equipped_in(LEFT), &"")

	_screen.choose(&"broquel")

	assert_eq(_detail.hand_texts(), [])
	assert_eq(_detail.action_text(), "Equip")


func test_until_the_left_hand_can_strike_the_bag_offers_it_only_shields() -> void:
	WornGear.left_hand_takes_weapons = false
	_screen.choose(&"adaga")

	assert_eq(_detail.hand_texts(), [], "no button for each hand")
	assert_eq(_detail.action_text(), "Equip")

	_detail.action_requested.emit(&"adaga")

	assert_eq(_inventory.equipped_in(RIGHT), &"adaga")

	_click(LEFT)

	assert_eq(_screen.shown_items(), [&"broquel"])

	_card(&"broquel").equip_requested.emit(&"broquel")

	assert_eq(_inventory.equipped_in(LEFT), &"", "the shield goes off")

	_card(&"broquel").equip_requested.emit(&"broquel")

	assert_eq(_inventory.equipped_in(LEFT), &"broquel", "and on as always")


func test_the_arrows_reach_the_places_and_enter_opens_one() -> void:
	_screen.show_tab(ItemCatalog.Tab.APPAREL)
	await wait_process_frames(2)
	_card(_screen.shown_items()[-1]).grab_focus()
	_press(&"ui_right")

	var owner: Control = _screen.get_viewport().gui_get_focus_owner()

	assert_true(_doll.is_ancestor_of(owner), "a place has the keyboard")

	_press(&"ui_accept")

	assert_ne(_doll.lit_place(), NONE)

	_click(ItemCatalog.Slot.NECKLACE)

	assert_true(_doll.is_ancestor_of(_screen.get_viewport().gui_get_focus_owner()), "no cards")


func test_the_arrows_go_through_all_eight_places_and_back_to_the_cards() -> void:
	var card: ItemCard = _card(_screen.shown_items()[0])

	await wait_process_frames(2)

	var places: Array = _reached_from(card).filter(_doll.is_ancestor_of)

	assert_eq(places.size(), 8)

	for button: Control in places:
		assert_has(_reached_from(button), card, "and back, from %s" % button.get_parent().name)


func test_a_weapon_is_weighed_against_the_hand_pointed_at() -> void:
	_inventory.add_item(&"espada_longa", 1)
	_inventory.equip(&"adaga", LEFT)
	_screen.choose(&"espada_longa")

	var against_right: String = _screen.compare_text()

	assert_string_contains(against_right, "Damage  50  »  60")

	_detail.hand_button(LEFT).mouse_entered.emit()

	assert_ne(_screen.compare_text(), against_right, "against the dagger")

	_detail.hand_button(LEFT).mouse_exited.emit()

	assert_eq(_screen.compare_text(), against_right)

	_click(LEFT)
	_screen.choose(&"espada_longa")

	assert_ne(_screen.compare_text(), against_right, "with the left hand lit, against its own")


func test_a_blade_against_a_shield_compares_only_what_both_have() -> void:
	var lines: Array[Array] = ItemStats.compare_lines(&"adaga", &"broquel")

	assert_eq(lines.size(), 1, str(lines))
	assert_string_starts_with(lines[0][0], "Weight")


func test_every_piece_that_can_be_worn_is_in_the_tab_its_place_opens() -> void:
	var items: Array = (
		ItemCatalog.ITEMS.keys()
		+ GatheredItems.ITEMS.keys()
		+ BossPrizes.ITEMS.keys()
		+ Jewels.ITEMS.keys()
	)

	for item: StringName in items:
		var slot: ItemCatalog.Slot = ItemCatalog.slot_of(item)

		if slot != NONE:
			_screen.show_place(NONE)
			_screen.show_place(slot)

			assert_eq(_screen.tab, ItemCatalog.info(item)["tab"], item)


func test_the_load_past_the_limit_is_a_warning() -> void:
	var heavy: Array[StringName] = [
		&"peitoral_ferro", &"elmo_ferro", &"grevas_ferro", &"manoplas_ferro", &"maca"
	]

	assert_false(HeroTotals.totals_of(_inventory)[-1][2])

	for item in heavy:
		_inventory.add_item(item, 1)
		_inventory.equip(item)

	var load: Array = HeroTotals.totals_of(_inventory)[-1]

	assert_gt(_inventory.total_stat(ItemCatalog.Stat.WEIGHT), PlayerOutfit.LOAD_LIMIT)
	assert_true(load[2])
	assert_string_ends_with(load[1], "Heavy")


## Everything the arrows get to, press after press, starting on a control.
func _reached_from(start: Control) -> Array:
	var reached: Dictionary[Control, bool] = {}
	var waiting: Array = [start]

	while not waiting.is_empty():
		var control: Control = waiting.pop_back()

		if control != null and not reached.has(control):
			reached[control] = true
			waiting.append_array(SIDES.map(control.find_valid_focus_neighbor))

	return reached.keys()


func _press(action: StringName) -> void:
	for is_down: bool in [true, false]:
		var press: InputEventAction = InputEventAction.new()

		press.action = action
		press.pressed = is_down
		Input.parse_input_event(press)
		Input.flush_buffered_events()


func _click(slot: ItemCatalog.Slot) -> void:
	var cell: Node = _doll.get("_tiles").get_node(NodePath(str(slot)))

	(cell.find_children("*", "Button", false, false)[0] as Button).pressed.emit()


func _card(item: StringName) -> ItemCard:
	return (_screen.get("_grid") as BagGrid).card_of(item)


func _sorted(items: Array[StringName]) -> Array:
	var names: Array = Array(items)

	names.sort_custom(func(first: String, second: String) -> bool: return first < second)

	return names
