extends GutTest
## Verifica a cadeia da morte até a bolsa e o efeito real de vestir, tirar e carregar.

const PLAYER := preload("res://features/player/player.tscn")
const Sets = preload("res://features/inventory/keep_sets.gd")
const INTEL := HeroAttributes.Stat.INTELLIGENCE

var _hero: PlayerController
var _bag: Inventory
var _combat: PlayerCombat


func before_each() -> void:
	_hero = PLAYER.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_bag = _hero.get_node(^"Inventory")
	_combat = _hero.get_node(^"PlayerCombat")


func _wear(role: String) -> void:
	for i in Sets.SLOTS.size():
		var item := Sets.piece(role, i)
		_bag.add_item(item, 1)
		_bag.equip(item)
		assert_eq(_bag.equipped_in(Sets.SLOTS[i]), item)


func test_every_guard_can_drop_all_four_uncommon_pieces_of_its_own_set() -> void:
	for role: String in Sets.SETS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 835
		var found := {}
		var skips := 0
		for i in 200:
			var loot := CreatureLoot.drops_of(Creature.Species.LIVING_ARMOR, rng, false, role)
			if loot.size() == 1:
				skips += 1
			else:
				found[loot[1]] = true
		assert_between(skips, 60, 140)
		assert_eq(found.size(), 4)
		for i in Sets.SLOTS.size():
			var item := Sets.piece(role, i)
			assert_has(found, item)
			assert_eq(ItemCatalog.info(item)["rarity"], 2)
			assert_true(ResourceLoader.exists(ItemCatalog.info(item)["model"]))
			assert_false(ItemCatalog.stat_lines(item).is_empty())
			assert_true(
				ShopCatalog.buys(
					ShopCatalog.Shop.ARMOR if role == "warrior" else ShopCatalog.Shop.TAILOR, item
				)
			)
	for piece in BossPrizes.KNIGHT_SET:
		assert_eq(ItemCatalog.info(piece)["rarity"], 3)
		assert_has(BossCatalog.rewards_of(&"boss_2"), piece)


func test_mage_bonuses_do_not_turn_into_permanent_levels_on_reload() -> void:
	var attr := _combat.attributes
	var mana := _combat.vitals.maximum(Vitals.Pool.MANA)
	var day := DayNightCycle.new()
	autofree(day)
	var keeper := HeroKeeper.new(_hero, day)
	add_child_autofree(keeper)
	_wear("mage")
	assert_eq(attr.level_of(INTEL), 14)
	assert_almost_eq(_combat.vitals.maximum(Vitals.Pool.MANA), mana + 36.0, 0.001)
	assert_gt(attr.damage_scale(INTEL), 1.0)
	_combat.keep_fallen["Crypt/archer/1"] = true
	var saved := keeper._sections()
	assert_eq(saved[HeroLedger.HERO]["attributes"]["INTELLIGENCE"], 10)
	saved[HeroLedger.CHESTS]["sealed_keep_gallery"] = ["anel_vigia"]
	_combat.keep_fallen.clear()
	var usual := BossLedger.path
	BossLedger.path = "user://test_keep_sets.cfg"
	HeroLedger.write(HeroLedger.text_of(saved), HeroLedger.file_path())
	keeper.open(HeroLedger.read())
	keeper._is_open = false
	DirAccess.remove_absolute(HeroLedger.file_path())
	BossLedger.path = usual
	assert_has(keeper._chests["sealed_keep_crypt"], "anel_vigia")
	assert_has(_combat.keep_fallen, "Crypt/archer/1")
	assert_eq(attr.level_of(INTEL), 14)
	for i in Sets.SLOTS.size():
		_bag.unequip(Sets.piece("mage", i))
	assert_eq(attr.level_of(INTEL), 10)
	assert_almost_eq(_combat.vitals.maximum(Vitals.Pool.MANA), mana, 0.001)


func test_light_sets_trade_burst_for_recovery_and_the_heavy_one_keeps_poise() -> void:
	var vitals := _combat.vitals
	var pool := Vitals.Pool.STAMINA
	var start := vitals.maximum(pool)
	_wear("assassin")
	assert_almost_eq(vitals.maximum(pool), start + 40.0, 0.001)
	assert_almost_eq(vitals.regen_scale_by_pool[pool], 1.12, 0.001)
	_wear("archer")
	assert_almost_eq(vitals.maximum(pool), start + 32.0, 0.001)
	assert_almost_eq(vitals.regen_scale_by_pool[pool], 1.16, 0.001)
	_wear("warrior")
	assert_eq(_combat.poise, 16.0)
	assert_eq(vitals.defense, 43.0)
	assert_eq(vitals.maximum(pool), start)
	assert_eq(_bag.items_in(ItemCatalog.Tab.APPAREL).size(), 12)
	assert_eq(PlayerOutfit.pieces_of(_bag), Sets.IRON)


func test_credit_for_a_killed_archer_passes_the_role_through_to_inventory() -> void:
	var archer := Creature.new()
	archer.species = Creature.Species.LIVING_ARMOR
	archer.tactics = ArmorTactics.of_role(ArmorTactics.ARCHER)
	archer.prey = _hero
	add_child_autofree(archer)
	var rng := RandomNumberGenerator.new()
	for value in 32:
		rng.seed = value
		var drop := Sets.drop("archer", rng)
		if not drop.is_empty():
			CreatureBlows.credit_kill(archer, _hero, value, false)
			assert_eq(_bag.count_of(drop), 1)
			assert_eq(_bag.count_of(&"mana_crystal"), 1)
			return
	fail_test("No archer drop")


func test_old_camp_loot_cannot_be_claimed_again_after_the_tier_change() -> void:
	var chest := DungeonChest.new()
	autofree(chest)
	chest.add_child(chest._lid)
	chest.loot = {&"capuz~1~80": 1, &"bread": 1}
	chest.recall(["capuz~4~80", DungeonChest.COINS])
	assert_has(chest.taken(), "capuz~1~80")
	assert_has(chest.taken(), DungeonChest.COINS)
	assert_does_not_have(chest.taken(), "bread")
