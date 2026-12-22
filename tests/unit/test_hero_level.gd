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
