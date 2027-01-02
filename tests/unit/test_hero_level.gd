extends GutTest
## O nível do herói vale por si (o dono, 21/12: "no nível 100 dou um soco nos bandidos do andar 1 e
## não mata eles"): dano, vida, mana e estamina crescem sem gastar ponto.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const MANA: Vitals.Pool = Vitals.Pool.MANA

var _player: PlayerController
var _combat: PlayerCombat
var _vitals: Vitals


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node("PlayerCombat")
	_vitals = _player.get_node("Vitals")


func test_one_jab_of_level_100_kills_a_bandit_even_through_the_buckler() -> void:
	var bandit: Creature = _bandit()

	_combat.set_level(100)
	_jab(bandit)

	assert_true(bandit.vitals.is_dead(), "sem gastar nenhum ponto de força")


func test_one_jab_of_level_1_does_not() -> void:
	var bandit: Creature = _bandit()

	_jab(bandit)

	assert_false(bandit.vitals.is_dead())
	assert_lt(bandit.vitals.share(HEALTH), 1.0, "mas fere")


func test_the_level_makes_spells_hurt_more_too() -> void:
	var impact: Impact = Impact.new(Vector3.ZERO, Vector3.FORWARD, 1.0, 300.0)
	var spell: Node = _player.get_node("CleaveSpell")
	var before: float = CreatureBlows.damage_of(impact, impact.energy, spell)

	_combat.set_level(11)

	assert_almost_eq(CreatureBlows.damage_of(impact, impact.energy, spell), before * 2.0, 0.01)


func test_the_bars_grow_with_the_level_and_come_back_down() -> void:
	_combat.set_level(100)

	assert_eq(_vitals.maximum(HEALTH), 2180.0)
	assert_eq(_vitals.maximum(MANA), 397.0)

	_combat.set_level(1)

	assert_eq(_vitals.maximum(HEALTH), 200.0)
	assert_eq(_vitals.maximum(MANA), 100.0)


func test_a_bigger_bar_takes_the_same_time_to_fill() -> void:
	var before: float = _vitals.regen_by_pool[MANA] / _vitals.maximum(MANA)

	_combat.set_level(100)

	assert_almost_eq(_vitals.regen_by_pool[MANA] / _vitals.maximum(MANA), before, 0.0001)
	assert_eq(PlayerCombat.REGEN_BY_POOL[MANA], 4.0, "the table stays")


func test_a_boss_met_at_his_level_takes_and_gives_as_before() -> void:
	var level: int = BossCatalog.of(&"boss_2")["level"]
	var boss: Boss = autofree(Boss.new(&"boss_2"))

	assert_almost_eq(
		HeroLevel.damage_scale(level) * HeroLevel.boss_share(boss.level),
		1.0,
		0.0001,
		"o golpe nele"
	)
	assert_almost_eq(
		HeroLevel.blow_scale(boss),
		_health_with_half_the_points(level, true) / _health_with_half_the_points(level, false),
		0.05,
		"o golpe dele contra a vida do herói"
	)
	assert_eq(HeroLevel.blow_scale(_bandit()), 1.0, "bicho comum fica como era")


func test_the_shield_pays_for_a_boss_blow_what_it_pays_for_any_other() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var toward: Vector3 = (_player.get_node("CharacterModel") as Node3D).global_basis.z
	var origin: Vector3 = _player.global_position + Vector3.UP + toward * 0.5
	var spent: Array[float] = []

	fighter.set_blocking(true)

	for author: Creature in [_bandit(), autofree(Boss.new(&"boss_2"))]:
		var before: float = _vitals.value(Vitals.Pool.STAMINA)

		_combat.take_world_impact(Impact.new(origin, -toward, 1.2, 50.0), author)
		spent.append(before - _vitals.value(Vitals.Pool.STAMINA))

	assert_gt(spent[0], 10.0, "o escudo segurou")
	assert_almost_eq(spent[1], spent[0], 1.0, "o nível do chefe não cansa mais o braço")


func test_a_potion_fills_the_same_part_of_a_bigger_bar() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var shares: Array[float] = []

	inventory.add_item(&"health_potion", 2)

	for level: int in [1, 100]:
		_combat.set_level(level)
		_vitals.refill()
		_vitals.take_damage(_vitals.maximum(HEALTH) * 0.9)
		inventory.use_item(&"health_potion")
		shares.append(_vitals.share(HEALTH))

	assert_gt(shares[0], 0.1, "a poção enche")
	assert_almost_eq(shares[1], shares[0], 0.01)


func test_the_last_xp_pays_exactly_for_all_five_attributes() -> void:
	var bag: Inventory = _player.get_node("Inventory")
	var coins: int = bag.coins
	var plan: Dictionary[HeroAttributes.Stat, int] = {}

	assert_eq(_combat.level, 1)
	assert_eq(_combat.unspent_points, 0)
	for stat: HeroAttributes.Stat in HeroAttributes.Stat.values():
		assert_eq(_combat.attributes.level_of(stat), 10)
		plan[stat] = 90

	_combat.earn_xp(10147499.0)
	assert_eq(_combat.level, 450)
	assert_eq(_combat.xp, 44999.0)
	assert_eq(_combat.xp_needed(), 45000.0)
	assert_eq(_combat.unspent_points, 449)
	assert_false(_combat.spend_points(plan))

	watch_signals(_combat)
	_combat.earn_xp(100000.0)
	assert_eq(_combat.level, 451)
	assert_eq(_combat.unspent_points, 450)
	assert_eq(_combat.xp, 0.0)
	assert_eq(_combat.xp_needed(), 0.0)
	assert_eq(_combat.xp_share(), 1.0)
	assert_true(_combat.spend_points(plan))
	for stat: HeroAttributes.Stat in plan:
		assert_eq(_combat.attributes.level_of(stat), 100)
	for spell: StringName in HeroAttributes.INTELLIGENCE_BY_SPELL:
		assert_true(_combat.attributes.knows(spell))

	var intelligence: int = _combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE)
	assert_eq(FireballLevels.table().unlocked_by(intelligence), FireballLevels.table().count())
	_combat.earn_xp(100000.0)
	assert_eq(_combat.unspent_points, 0)
	assert_eq(_combat.xp, 0.0)
	assert_signal_emit_count(_combat, "leveled_up", 1)
	assert_eq(bag.coins - coins, 2038500)
	assert_eq(_vitals.maximum(HEALTH), 10000.0)
	assert_eq(_vitals.maximum(MANA), 1920.0)
	assert_eq(_vitals.maximum(Vitals.Pool.STAMINA), 670.0)


func test_level_100_save_keeps_progress_and_can_keep_growing() -> void:
	var keeper: HeroKeeper = autofree(HeroKeeper.new(_player, autofree(DayNightCycle.new())))
	var bag: Inventory = _player.get_node("Inventory")
	var coins: int = bag.coins

	keeper._restore_strength(
		{"level": 100, "xp": 9999.0, "points": 9, "attributes": {"STRENGTH": 100}}
	)
	assert_eq(_combat.level, 100)
	assert_eq(_combat.attributes.level_of(HeroAttributes.Stat.STRENGTH), 100)
	assert_eq(_combat.unspent_points, 9)
	assert_eq(_combat.xp, 9999.0)
	assert_eq(bag.coins, coins)
	_combat.earn_xp(1.0)
	assert_eq(_combat.level, 101)
	assert_eq(_combat.unspent_points, 10)
	assert_eq(bag.coins, coins + 2020)


func test_save_past_the_new_cap_keeps_only_spendable_points_and_no_extra_levels() -> void:
	var keeper: HeroKeeper = autofree(HeroKeeper.new(_player, autofree(DayNightCycle.new())))

	watch_signals(_combat)
	keeper._restore_strength(
		{"level": 500, "xp": 2000.0, "points": 409, "attributes": {"HEALTH": 100}}
	)
	assert_eq(_combat.level, 451)
	assert_eq(_combat.xp, 0.0)
	assert_eq(_combat.attributes.level_of(HeroAttributes.Stat.HEALTH), 100)
	assert_eq(_vitals.maximum(HEALTH), 10000.0)
	assert_eq(_combat.unspent_points, 360)
	var file: ConfigFile = ConfigFile.new()
	var saved: Dictionary = {}

	assert_eq(file.parse(HeroLedger.text_of(keeper._sections())), OK)
	for key in file.get_section_keys(HeroLedger.HERO):
		saved[key] = file.get_value(HeroLedger.HERO, key)
	_combat.set_level(1)
	_combat.unspent_points = 0
	keeper._restore_strength(saved)
	assert_eq(_combat.level, 451)
	assert_eq(_combat.xp, 0.0)
	assert_eq(_combat.unspent_points, 360)
	assert_eq(_vitals.maximum(HEALTH), 10000.0)
	assert_signal_not_emitted(_combat, "leveled_up")


func test_boss_meets_the_hero_at_the_new_cap() -> void:
	var boss: Boss = Boss.new(&"boss_2")

	boss.prey = _player
	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(boss)
	boss.set_physics_process(false)
	_combat.set_level(451)
	boss.rouse()
	assert_eq(boss.level, 451)
	assert_almost_eq(HeroLevel.boss_share(boss.level) * HeroLevel.damage_scale(451), 1.0, 0.0001)
	assert_almost_eq(HeroLevel.blow_scale(boss), 32.5, 0.0001)


func test_an_old_admin_max_save_earns_no_unusable_points() -> void:
	var keeper: HeroKeeper = autofree(HeroKeeper.new(_player, autofree(DayNightCycle.new())))
	var attributes: Dictionary = {}

	for stat: String in HeroAttributes.Stat:
		attributes[stat] = 100
	keeper._restore_strength({"level": 100, "points": 0, "attributes": attributes})
	_combat.earn_xp(10000.0)
	assert_eq(_combat.level, 101)
	assert_eq(_combat.unspent_points, 0)


## A vida do herói com metade dos pontos nela, com ou sem o que o nível dá sozinho.
func _health_with_half_the_points(level: int, with_level: bool) -> float:
	var points: float = HeroAttributes.gained(
		HeroAttributes.Stat.HEALTH, HeroAttributes.START_LEVEL + ceili((level - 1) * 0.5)
	)

	return (
		PlayerCombat.MAX_BY_POOL[HEALTH]
		+ points
		+ (HeroLevel.gained(HEALTH, level) if with_level else 0.0)
	)


func _bandit() -> Creature:
	var bandit: Creature = Creature.new()

	bandit.species = Creature.Species.BANDIT
	bandit.prey = _player
	bandit.ground = func(_x: float, _z: float) -> float: return 0.0
	bandit.position = Vector3(30.0, 0.0, 0.0)
	bandit.group = [bandit]
	add_child_autofree(bandit)

	return bandit


## A frente do bandido, onde o broquel segura.
func _jab(bandit: Creature) -> void:
	var toward: Vector3 = -bandit.global_basis.z
	var energy: float = FighterMoves.ENERGY_BY_MOVE[FighterMoves.Move.JAB]

	bandit.take_world_impact(
		Impact.new(bandit.global_position + Vector3.UP * 0.9, toward, 0.6, energy), _player
	)
