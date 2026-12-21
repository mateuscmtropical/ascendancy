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
