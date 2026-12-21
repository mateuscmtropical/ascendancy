extends GutTest
## A weapon in each hand (P50), as in Elden Ring: any weapon also goes in the left hand, and the
## same one goes in both only if the hero owns two.

const OFF: ItemCatalog.Slot = ItemCatalog.Slot.OFF_HAND
const MAIN: ItemCatalog.Slot = ItemCatalog.Slot.MAIN_HAND


func before_each() -> void:
	WornGear.left_hand_takes_weapons = true


func after_each() -> void:
	WornGear.left_hand_takes_weapons = WornGear.LEFT_HAND_TAKES_WEAPONS


func test_a_weapon_goes_in_the_left_hand_in_place_of_the_shield() -> void:
	var inventory: Inventory = _bag({&"adaga": 1, &"espada_curta": 1, &"broquel": 1})

	inventory.toggle_equip(&"adaga", OFF)

	assert_eq(inventory.equipped_in(MAIN), &"espada_curta")
	assert_eq(inventory.equipped_in(OFF), &"adaga")
	assert_false(inventory.is_equipped(&"broquel"))


func test_a_single_weapon_changes_hands() -> void:
	var inventory: Inventory = _bag({&"espada_curta": 1})

	inventory.toggle_equip(&"espada_curta", OFF)

	assert_eq(inventory.equipped_in(MAIN), &"")
	assert_eq(inventory.equipped_in(OFF), &"espada_curta")


func test_two_copies_fill_both_hands_and_neither_is_for_sale() -> void:
	var inventory: Inventory = _bag({&"adaga": 2})

	inventory.toggle_equip(&"adaga", OFF)

	assert_eq(inventory.equipped_in(MAIN), &"adaga")
	assert_eq(inventory.equipped_in(OFF), &"adaga")
	assert_eq(inventory.sellable_count(&"adaga"), 0)


func test_both_weapons_weigh() -> void:
	var inventory: Inventory = _bag({&"adaga": 2})
	var one: float = inventory.total_stat(ItemCatalog.Stat.WEIGHT)

	inventory.toggle_equip(&"adaga", OFF)

	assert_almost_eq(inventory.total_stat(ItemCatalog.Stat.WEIGHT), one * 2.0, 0.001)


func test_losing_one_of_two_copies_empties_the_left_hand() -> void:
	var inventory: Inventory = _bag({&"adaga": 2})

	inventory.toggle_equip(&"adaga", OFF)
	inventory.remove_item(&"adaga", 1)

	assert_eq(inventory.equipped_in(MAIN), &"adaga")
	assert_eq(inventory.equipped_in(OFF), &"")


func test_armor_and_shields_keep_to_their_place() -> void:
	assert_false(WornGear.fits(&"broquel", MAIN))
	assert_true(WornGear.fits(&"broquel", OFF))
	assert_false(WornGear.fits(&"adaga", ItemCatalog.Slot.HEAD))


func test_until_it_can_strike_the_left_hand_takes_only_shields() -> void:
	WornGear.left_hand_takes_weapons = false

	var inventory: Inventory = _bag({&"adaga": 1, &"espada_curta": 1, &"broquel": 1})

	inventory.toggle_equip(&"adaga", OFF)

	assert_eq(inventory.equipped_in(OFF), &"broquel")
	assert_eq(inventory.equipped_in(MAIN), &"espada_curta")


func _bag(items: Dictionary[StringName, int]) -> Inventory:
	var inventory: Inventory = Inventory.new()

	inventory.starting_items = items
	add_child_autofree(inventory)

	return inventory
