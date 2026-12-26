extends GutTest
## Equipamento (ItemCatalog, Inventory, Vitals, UnarmedFighter, ShopCatalog): sem roupa a defesa é
## zero e o dano é o de antes; o sobretudo do chefe defende como o peitoral de ferro; vida e
## estamina a mais saem limpas ao desequipar e não crescem com o nível; carga pesada freia a
## estamina; a arma muda força, alcance e velocidade só do corte; cada loja vende só o do ofício
## dela, nenhum item em duas vitrines; o bicho deixa o material e, às vezes, roupa sorteada.

const ENERGY: float = 40.0

var _inventory: Inventory
var _vitals: Vitals


func before_each() -> void:
	_vitals = Vitals.new()
	_vitals.max_by_pool = {Vitals.Pool.HEALTH: 200.0, Vitals.Pool.STAMINA: 100.0}
	_inventory = Inventory.new()
	add_child_autofree(_vitals)
	add_child_autofree(_inventory)


func test_the_starting_gear_lets_the_whole_blow_through() -> void:
	assert_eq(_inventory.total_stat(ItemCatalog.Stat.DEFENSE), 0.0)
	assert_eq(_vitals.after_defense(ENERGY), ENERGY, "o dano de hoje, sem tirar nem pôr")
	assert_eq(Vitals.passing_share(0.0), 1.0)


func test_armor_cuts_the_blow_without_ever_zeroing_it() -> void:
	_vitals.defense = 30.0

	assert_almost_eq(_vitals.after_defense(ENERGY), ENERGY * 100.0 / 130.0, 0.001)

	_vitals.defense = 1000.0

	assert_gt(_vitals.after_defense(ENERGY), 0.0)


func test_the_black_overcoat_guards_like_the_iron_breastplate_and_weighs_less() -> void:
	var coat: Dictionary = ItemCatalog.stats_of(&"sobretudo_preto")
	var plate: Dictionary = ItemCatalog.stats_of(&"peitoral_ferro")

	assert_eq(ItemCatalog.slot_of(&"sobretudo_preto"), ItemCatalog.Slot.BODY)
	assert_gte(coat[ItemCatalog.Stat.DEFENSE], plate[ItemCatalog.Stat.DEFENSE])
	assert_lt(coat[ItemCatalog.Stat.WEIGHT], plate[ItemCatalog.Stat.WEIGHT])
	assert_eq(ItemCatalog.ITEMS[&"sobretudo_preto"]["rarity"], 5)


func test_wearing_sums_the_defense_of_every_slot() -> void:
	_wear([&"elmo_ferro", &"peitoral_ferro", &"grevas_ferro", &"anel_vigia"])

	assert_eq(_inventory.total_stat(ItemCatalog.Stat.DEFENSE), 16.0 + 20.0 + 16.0 + 12.0)

	_inventory.unequip(&"peitoral_ferro")

	assert_eq(_inventory.total_stat(ItemCatalog.Stat.DEFENSE), 44.0)


func test_one_piece_per_slot() -> void:
	_wear([&"gibao", &"sobretudo_couro"])

	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.BODY), &"sobretudo_couro")
	assert_false(_inventory.is_equipped(&"gibao"), "o gibão sai quando o sobretudo entra")


func test_health_bonus_comes_off_clean_and_does_not_grow_with_the_level() -> void:
	_vitals.set_bonus(Vitals.Pool.HEALTH, 30.0)

	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 230.0)

	_vitals.scale_maximums(1.1)

	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 250.0, "220 do nível + 30 da roupa")

	_vitals.set_bonus(Vitals.Pool.HEALTH, 0.0)

	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 220.0)
	assert_lte(_vitals.value(Vitals.Pool.HEALTH), 220.0, "a barra não passa do máximo novo")


func test_heavy_load_slows_the_stamina_back() -> void:
	assert_false(PlayerOutfit.is_heavy(_inventory.total_stat(ItemCatalog.Stat.WEIGHT)))

	_wear([&"elmo_ferro", &"peitoral_ferro", &"manoplas_ferro", &"grevas_ferro", &"maca"])

	assert_true(PlayerOutfit.is_heavy(_inventory.total_stat(ItemCatalog.Stat.WEIGHT)))
	assert_true(PlayerOutfit.is_heavy(PlayerOutfit.LOAD_LIMIT + 1.0))


func test_the_weapon_scales_only_the_slash() -> void:
	var fighter: UnarmedFighter = autofree(UnarmedFighter.new())
	var plain: Impact
	var long: Impact

	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	plain = fighter.impact_of(UnarmedFighter.Move.SLASH_DIAGONAL, Vector3.ZERO, Vector3.FORWARD)
	fighter.weapon.power = 1.2
	fighter.weapon.reach = 0.3
	long = fighter.impact_of(UnarmedFighter.Move.SLASH_DIAGONAL, Vector3.ZERO, Vector3.FORWARD)

	assert_almost_eq(long.energy, plain.energy * 1.2, 0.001)
	assert_gt(long.origin.length(), plain.origin.length(), "a espada longa alcança mais")


func test_a_short_weapon_never_reaches_behind_the_body() -> void:
	var fighter: UnarmedFighter = autofree(UnarmedFighter.new())
	var stab: Impact

	fighter.weapon.reach = ItemCatalog.stats_of(&"adaga")[ItemCatalog.Stat.REACH]
	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	stab = fighter.impact_of(UnarmedFighter.Move.SLASH_DIAGONAL, Vector3.ZERO, Vector3.FORWARD)

	assert_gt(-stab.origin.z - stab.radius, 0.0, "o raio fica à frente do corpo")


func test_speed_changes_the_slash_clip_but_not_the_punch() -> void:
	var fighter: UnarmedFighter = autofree(UnarmedFighter.new())
	var punch_speed: float = fighter.animation_speed_of(UnarmedFighter.Move.JAB)
	var slash_speed: float = fighter.animation_speed_of(UnarmedFighter.Move.SLASH_CHOP)

	fighter.weapon.speed = 0.8

	assert_almost_eq(
		fighter.animation_speed_of(UnarmedFighter.Move.SLASH_CHOP), slash_speed * 0.8, 0.0001
	)
	assert_eq(fighter.animation_speed_of(UnarmedFighter.Move.JAB), punch_speed)


func test_every_weapon_plays_differently() -> void:
	var seen: Dictionary[String, StringName] = {}

	for item in ItemCatalog.ITEMS:
		var stats: Dictionary = ItemCatalog.stats_of(item)
		var key: String = str(stats.get(ItemCatalog.Stat.POWER), stats.get(ItemCatalog.Stat.SPEED))

		if ItemCatalog.slot_of(item) != ItemCatalog.Slot.MAIN_HAND:
			continue

		assert_false(seen.has(key), "%s joga igual a %s" % [item, seen.get(key, &"")])
		seen[key] = item

	assert_gte(seen.size(), 7, "espada curta, adaga, clava, machado, maça, espada longa e lança")


func test_no_item_is_sold_in_two_shops() -> void:
	var on_sale: Array[StringName] = []
	var unique: Dictionary[StringName, bool] = {}

	for shop in ShopCatalog.SHOPS:
		on_sale.append_array(ShopCatalog.stock_of(shop))

	for item in on_sale:
		unique[item] = true

	assert_eq(unique.size(), on_sale.size(), "um item em duas lojas: %s" % [on_sale])


func test_each_shop_sells_only_its_trade() -> void:
	var tabs_by_shop: Dictionary[ShopCatalog.Shop, Array] = {
		ShopCatalog.Shop.SMITH: [ItemCatalog.Tab.WEAPONS],
		ShopCatalog.Shop.ARMOR: [ItemCatalog.Tab.APPAREL],
		ShopCatalog.Shop.TAILOR: [ItemCatalog.Tab.APPAREL],
		ShopCatalog.Shop.INN: [ItemCatalog.Tab.CONSUMABLES],
		ShopCatalog.Shop.ALCHEMY: [ItemCatalog.Tab.CONSUMABLES],
		ShopCatalog.Shop.MAGIC: [ItemCatalog.Tab.CONSUMABLES, ItemCatalog.Tab.APPAREL],
		ShopCatalog.Shop.GENERAL: [ItemCatalog.Tab.CONSUMABLES],
	}

	for shop in tabs_by_shop:
		var tabs: Array = ShopCatalog.stock_of(shop).map(
			func(item: StringName) -> ItemCatalog.Tab: return ItemCatalog.info(item)["tab"]
		)

		assert_true(tabs.all(tabs_by_shop[shop].has), ShopCatalog.SHOPS[shop]["name"])


func test_the_armorer_sells_iron_and_the_tailor_sells_cloth() -> void:
	var armorer: Array[StringName] = ShopCatalog.stock_of(ShopCatalog.Shop.ARMOR)
	var tailor: Array[StringName] = ShopCatalog.stock_of(ShopCatalog.Shop.TAILOR)

	assert_true(armorer.has(&"peitoral_ferro"))
	assert_true(tailor.has(&"sobretudo_couro"))
	assert_true(tailor.has(&"gibao"))
	assert_false(tailor.has(&"sobretudo_preto"), "o sobretudo preto só cai sorteado")


func test_a_kill_leaves_the_usual_drop_and_the_same_seed_the_same_piece() -> void:
	var twin: Inventory = Inventory.new()
	var swords: int = _inventory.count_of(&"espada_curta")

	add_child_autofree(twin)

	for seed in range(40):
		_inventory.pick_up_loot(Creature.Species.BANDIT, seed)
		twin.pick_up_loot(Creature.Species.BANDIT, seed)

	assert_eq(_inventory.count_of(&"espada_curta"), swords + 40, "o drop de sempre")
	assert_eq(_inventory.items_in(ItemCatalog.Tab.APPAREL), twin.items_in(ItemCatalog.Tab.APPAREL))
	assert_false(_inventory.items_in(ItemCatalog.Tab.APPAREL).is_empty(), "20% em 40 mortes")


func test_every_piece_has_stats_a_model_and_a_place() -> void:
	for item in ItemCatalog.ITEMS:
		var is_gear: bool = ItemCatalog.slot_of(item) != ItemCatalog.Slot.NONE

		assert_true(ResourceLoader.exists(ItemCatalog.ITEMS[item]["model"]), item)
		assert_eq(not ItemCatalog.stats_of(item).is_empty(), is_gear, item)


func test_stat_lines_read_like_the_panel() -> void:
	assert_eq(
		ItemCatalog.stat_lines(&"espada_longa"),
		PackedStringArray(["Damage  60", "Strikes in  0.30 s", "Reach  1.3 m", "Weight  5"])
	)
	assert_eq(ItemCatalog.stat_lines(&"bread"), PackedStringArray())


func test_a_piece_compares_with_the_worn_one_better_in_green_worse_in_red() -> void:
	var lines: Array[Array] = ItemStats.compare_lines(&"espada_longa", &"espada_curta")
	var by_name: Dictionary[String, int] = {}

	for line in lines:
		by_name[line[0].get_slice("  ", 0)] = line[1]

	assert_eq(by_name.size(), 4, str(lines))
	assert_eq(by_name["Damage"], 1, "more damage is better")
	assert_eq(by_name["Weight"], -1, "a heavier sword is worse")
	assert_eq(ItemStats.compare_lines(&"espada_curta", &"espada_curta"), [] as Array[Array])
	assert_eq(ItemStats.compare_lines(&"bread", &""), [] as Array[Array])


func _wear(items: Array[StringName]) -> void:
	for item in items:
		_inventory.add_item(item, 1)
		_inventory.equip(item)
