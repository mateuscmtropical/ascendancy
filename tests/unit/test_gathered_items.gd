extends GutTest
## Madeira, pedra e as duas flores (GatheredItems): cartões da aba Materials, comuns, com modelo.

var _inventory: Inventory


func before_each() -> void:
	_inventory = add_child_autoqfree(Inventory.new())


func test_every_gathered_item_is_a_common_material_with_a_model() -> void:
	for item in GatheredItems.ITEMS:
		var info: Dictionary = ItemCatalog.info(item)

		assert_eq(info["tab"], ItemCatalog.Tab.MATERIALS, item)
		assert_eq(info["rarity"], 1, item)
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
