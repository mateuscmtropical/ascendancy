extends GutTest
## The coins left where the hero fell (CoinStain): falling again after taking them back works.


func test_falling_again_after_taking_the_coins_back() -> void:
	var hero: Node3D = Node3D.new()
	var bag: Inventory = Inventory.new()
	var stain: CoinStain
	var again: CoinStain

	add_child_autofree(hero)
	bag.name = "Inventory"
	hero.add_child(bag)
	bag.coins = 40
	stain = CoinStain.drop_at_fall(hero, null)
	assert_eq(stain.coins, 40)
	assert_eq(bag.coins, 0)
	bag.coins = 25
	stain.free()
	again = CoinStain.drop_at_fall(hero, stain)
	assert_eq(again.coins, 25, "the second fall leaves a new stain")
	again.free()


func test_nothing_in_the_bag_leaves_nothing() -> void:
	var hero: Node3D = Node3D.new()

	add_child_autofree(hero)
	assert_null(CoinStain.drop_at_fall(hero, null))
