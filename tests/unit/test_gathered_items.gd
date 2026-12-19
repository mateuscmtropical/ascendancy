extends GutTest
## Madeira, pedra, flores e o que o rebanho solta (GatheredItems): aba, qualidade e modelo.

var _inventory: Inventory


func before_each() -> void:
	_inventory = add_child_autoqfree(Inventory.new())


func test_what_lies_in_the_world_is_a_common_material() -> void:
	for item: StringName in [&"wood", &"stone", &"meadow_flower", &"tall_flower"]:
		var info: Dictionary = ItemCatalog.info(item)

		assert_eq(info["tab"], ItemCatalog.Tab.MATERIALS, item)
		assert_eq(info["rarity"], 1, item)


func test_every_item_has_a_model_and_what_heals_is_food() -> void:
	for item in GatheredItems.ITEMS:
		var info: Dictionary = ItemCatalog.info(item)
		var tab: ItemCatalog.Tab = (
			ItemCatalog.Tab.CONSUMABLES if info.has("restores") else ItemCatalog.Tab.MATERIALS
		)

		assert_eq(info["tab"], tab, item)
		assert_true(ResourceLoader.exists(info["model"]), item)


func test_the_catalog_knows_them_and_the_bag_lists_them() -> void:
	_inventory.pick_up(&"wood", 3)
	_inventory.pick_up(&"stone", 2)
	_inventory.add_item(&"boar_tusk", 1)

	assert_eq(ItemCatalog.info(&"wood")["name"], "Wood")
	assert_eq(_inventory.count_of(&"wood"), 3)
	assert_eq(_inventory.items_in(ItemCatalog.Tab.MATERIALS).size(), 3)


func test_every_flower_of_the_world_has_an_item() -> void:
	assert_true(GatheredItems.ITEMS.has(GatheredItems.FLOWER_BY_KIND[WildsFlora.Kind.FLOWER_SMALL]))
	assert_true(GatheredItems.ITEMS.has(GatheredItems.FLOWER_BY_KIND[WildsFlora.Kind.FLOWER_TALL]))
