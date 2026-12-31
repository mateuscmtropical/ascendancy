extends GutTest
## A origem escolhe o tipo. A peça mantém as estrelas e os bônus do catálogo.
const DRAWS: int = 400


func test_the_tailor_sells_only_common_clothes() -> void:
	for item in ShopCatalog.stock_of(ShopCatalog.Shop.TAILOR):
		var defense: float = ItemCatalog.stats_of(item)[ItemCatalog.Stat.DEFENSE]

		assert_eq(ItemCatalog.info(item)["rarity"], 1, item)
		assert_lte(defense, GearRoll.DEFENSE_BY_TIER[1].y, item)


func test_a_boss_always_leaves_a_high_tier_piece() -> void:
	var rng: RandomNumberGenerator = _seeded(3)

	for draw in range(DRAWS):
		var piece: StringName = GearRoll.drop_from(GearRoll.Source.BOSS, rng)

		assert_eq(GearRoll.kind_of(piece), &"sobretudo_preto")
		assert_gte(ItemCatalog.info(piece)["rarity"], 4, piece)


func test_the_same_kind_always_keeps_the_catalog_tier() -> void:
	var rng: RandomNumberGenerator = _seeded(11)
	var tiers: Dictionary[int, bool] = {}

	for draw in range(DRAWS * 5):
		var piece: StringName = GearRoll.drop_from(GearRoll.Source.THIEF, rng)

		if GearRoll.kind_of(piece) == &"sobretudo_couro":
			tiers[ItemCatalog.info(piece)["rarity"]] = true

	assert_eq(tiers.keys(), [1] as Array[int])


func test_the_same_seed_rolls_the_same_pieces() -> void:
	var first: RandomNumberGenerator = _seeded(42)
	var second: RandomNumberGenerator = _seeded(42)
	var drops: Array[StringName] = []
	var again: Array[StringName] = []

	for draw in range(DRAWS):
		drops.append(GearRoll.drop_from(GearRoll.Source.MOB, first))
		again.append(GearRoll.drop_from(GearRoll.Source.MOB, second))

	assert_eq(drops, again)
	assert_true(drops.any(func(piece: StringName) -> bool: return not piece.is_empty()))


func test_the_defense_falls_in_the_tier_range_whatever_the_kind() -> void:
	var low: Dictionary = ItemCatalog.stats_of(GearRoll.rolled(&"luvas_couro", 5, 0.0))
	var high: Dictionary = ItemCatalog.stats_of(GearRoll.rolled(&"capuz", 5, 1.0))
	var plate: Dictionary = ItemCatalog.stats_of(&"peitoral_ferro")

	assert_eq(low[ItemCatalog.Stat.DEFENSE], GearRoll.DEFENSE_BY_TIER[1].x)
	assert_eq(high[ItemCatalog.Stat.DEFENSE], GearRoll.DEFENSE_BY_TIER[1].y)
	assert_lt(low[ItemCatalog.Stat.DEFENSE], plate[ItemCatalog.Stat.DEFENSE])
	assert_eq(high[ItemCatalog.Stat.WEIGHT], 1.0, "o peso é do tipo: o capuz segue leve")
	assert_eq(high[ItemCatalog.Stat.STAMINA], 10.0, "a estamina do capuz não muda")


func test_mobs_mostly_leave_common_pieces_and_thieves_better_ones() -> void:
	assert_gt(_average_tier(GearRoll.Source.THIEF), _average_tier(GearRoll.Source.MOB))
	assert_lt(_average_tier(GearRoll.Source.MOB), 2.0)


func test_a_rolled_piece_is_worn_and_sold_like_any_item() -> void:
	var inventory: Inventory = add_child_autofree(Inventory.new())
	var piece: StringName = GearRoll.rolled(&"sobretudo_couro", 4, 0.5)

	inventory.add_item(piece, 1)
	inventory.equip(piece)

	assert_eq(inventory.equipped_in(ItemCatalog.Slot.BODY), piece)
	assert_eq(inventory.total_stat(ItemCatalog.Stat.DEFENSE), 4.0)
	assert_eq(ItemCatalog.sell_price(piece), GearRoll.VALUE_BY_TIER[1] / 2)
	assert_eq(inventory.items_in(ItemCatalog.Tab.APPAREL), [piece])
	assert_eq(ItemCatalog.info(&"nao_existe~3~50"), {})


func _average_tier(source: GearRoll.Source) -> float:
	var rng: RandomNumberGenerator = _seeded(7)
	var tiers: Array = []

	for draw in range(DRAWS * 5):
		tiers.append(ItemCatalog.info(GearRoll.drop_from(source, rng)).get("rarity", 0))

	tiers = tiers.filter(func(tier: int) -> bool: return tier > 0)

	return (
		tiers.reduce(func(sum: int, tier: int) -> int: return sum + tier, 0) / float(tiers.size())
	)


func _seeded(seed: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	rng.seed = seed

	return rng


func test_old_rolls_stack_without_losing_the_lock_or_the_equipped_piece() -> void:
	var bag: Inventory = add_child_autofree(Inventory.new())
	var old := {
		"items": {"capuz~5~80": 1, "capuz~3~80": 2, "espada_curta+2": 1},
		"locked": ["capuz~5~80", "capuz~3~80"],
		"worn": {"HEAD": "capuz~5~80"}
	}
	KeptBag.bring_back(bag, old)
	var hood := &"capuz~1~80"
	assert_eq(bag.count_of(hood), 3)
	assert_true(bag.marks.is_locked(hood))
	assert_eq(bag.equipped_in(ItemCatalog.Slot.HEAD), hood)
	assert_eq(bag.count_of(&"espada_curta+2"), 1)
	assert_eq(ItemCatalog.info(&"capuz~5~80"), ItemCatalog.info(hood))
	var saved := KeptBag.of(bag)
	KeptBag.bring_back(bag, saved)
	assert_eq(KeptBag.of(bag), saved)
