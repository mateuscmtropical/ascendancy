extends GutTest
## Força e inteligência (o dono, 15/12): a força deixa os golpes do herói mais fortes; as magias
## pedem inteligência além da mana e ficam mais fortes com ela. Quem não gasta pontos luta como
## antes.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STRENGTH: HeroAttributes.Stat = HeroAttributes.Stat.STRENGTH
const INTELLIGENCE: HeroAttributes.Stat = HeroAttributes.Stat.INTELLIGENCE

var _player: PlayerController
var _combat: PlayerCombat
var _vitals: Vitals


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node("PlayerCombat")
	_vitals = _player.get_node("Vitals")


func test_without_points_a_hand_blow_hurts_as_before() -> void:
	var impact: Impact = _hand_blow()

	assert_eq(
		CreatureBlows.damage_of(impact, impact.energy, _player),
		Vitals.damage_from_energy(impact.energy)
	)


func test_strength_makes_the_heros_hand_blows_hurt_more() -> void:
	var impact: Impact = _hand_blow()
	var before: float = CreatureBlows.damage_of(impact, impact.energy, _player)

	_raise(STRENGTH, 2)

	assert_almost_eq(
		CreatureBlows.damage_of(impact, impact.energy, _player),
		before * HeroAttributes.damage_scale_at(STRENGTH, 12),
		0.001
	)
	assert_gt(HeroAttributes.damage_scale_at(STRENGTH, 12), 1.0)


## The heavy cuts go over 100 of energy, where the spells' energies were told apart: they grew with
## intelligence and not with strength.
func test_a_heavy_cut_grows_with_strength_and_not_with_intelligence() -> void:
	var heavy: Impact = Impact.new(Vector3.ZERO, Vector3.FORWARD, 1.0, 164.0)
	var before: float = CreatureBlows.damage_of(heavy, heavy.energy, _player)

	_raise(INTELLIGENCE, 10)
	assert_eq(CreatureBlows.damage_of(heavy, heavy.energy, _player), before)

	_raise(STRENGTH, 2)
	assert_almost_eq(
		CreatureBlows.damage_of(heavy, heavy.energy, _player),
		before * HeroAttributes.damage_scale_at(STRENGTH, 12),
		0.001
	)


func test_intelligence_makes_every_spell_hurt_more_and_leaves_the_hand_alone() -> void:
	var spell: Impact = Impact.new(Vector3.ZERO, Vector3.FORWARD, 1.0, 600.0)
	var blow: Impact = _hand_blow()
	var ball: Fireball = autofree(Fireball.new())

	_raise(INTELLIGENCE, 10)
	ball.caster = _player

	for source: Node in [
		_player.get_node("CleaveSpell"),
		_player.get_node("ExplosionSpell"),
		_player.get_node("DragonSpell"),
		ball,
	]:
		assert_almost_eq(
			CreatureBlows.damage_of(spell, spell.energy, source),
			Vitals.damage_from_energy(spell.energy) * 1.5,
			0.001,
			str(source)
		)

	assert_eq(
		CreatureBlows.damage_of(blow, blow.energy, _player), Vitals.damage_from_energy(blow.energy)
	)


func test_strength_does_not_touch_spells_or_other_hitters() -> void:
	var spell: Impact = Impact.new(Vector3.ZERO, Vector3.FORWARD, 1.0, 600.0)
	var blow: Impact = _hand_blow()

	_raise(STRENGTH, 3)

	assert_eq(
		CreatureBlows.damage_of(spell, spell.energy, _player.get_node("CleaveSpell")),
		Vitals.damage_from_energy(spell.energy),
		"a magia não cresce com a força"
	)
	assert_eq(
		CreatureBlows.damage_of(blow, blow.energy, null),
		Vitals.damage_from_energy(blow.energy),
		"outro golpe (sem herói) também não"
	)


func test_a_spell_short_of_intelligence_does_not_open_or_spend_mana() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var explosion: Node3D = _player.get_node("ExplosionSpell")

	assert_false(wheel.knows(explosion), "a explosão pede mais que a inteligência inicial")

	wheel.call(&"_charge", explosion)

	assert_null(wheel.charging_spell)
	assert_eq(_vitals.value(Vitals.Pool.MANA), _vitals.maximum(Vitals.Pool.MANA))


func test_the_starting_spells_need_no_points() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	assert_true(wheel.knows(_player.get_node("FireballSpell")))
	assert_true(wheel.knows(_player.get_node("CleaveSpell")))


func test_enough_intelligence_opens_the_spell() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var explosion: Node3D = _player.get_node("ExplosionSpell")
	var asks: int = HeroAttributes.intelligence_for(&"ExplosionSpell")

	_raise(INTELLIGENCE, asks - HeroAttributes.START_LEVEL)
	wheel.call(&"_charge", explosion)

	assert_eq(wheel.charging_spell, explosion)

	wheel.cancel_cast()


func test_the_wheel_says_what_a_locked_spell_needs() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var notes: PackedStringArray = wheel.spell_notes()
	var index: int = wheel.spells.find(_player.get_node("ExplosionSpell"))

	assert_eq(
		notes[index], "Needs Intelligence %d" % HeroAttributes.intelligence_for(&"ExplosionSpell")
	)
	assert_eq(notes[wheel.spells.find(_player.get_node("CleaveSpell"))], "")
	assert_eq(notes[wheel.spells.find(_player.get_node("FireballSpell"))], "Level I, II at 13")


## O dono, 20/12: ganho fixo, como o Elden Ring (docs/review/atributos_referencias.md), e não 25%
## em cima do total, que levava a vida a 161.876.
func test_a_point_adds_a_fixed_amount_that_shrinks_at_the_soft_caps() -> void:
	var health: HeroAttributes.Stat = HeroAttributes.Stat.HEALTH
	var expected: Dictionary[int, float] = {10: 200.0, 11: 216.0, 40: 680.0, 60: 880.0, 100: 1000.0}

	for level in expected:
		_combat.attributes.set_level(health, level, _vitals)
		assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), expected[level], "level %d" % level)

	_combat.attributes.set_level(health, 10, _vitals)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 200.0, "and back")


func test_every_point_up_to_the_top_gives_something() -> void:
	for stat in HeroAttributes.GAIN_BY_STAT:
		var gain: Vector3 = HeroAttributes.GAIN_BY_STAT[stat]

		assert_gt(gain.z, 0.0)
		assert_gte(gain.y, gain.z)
		assert_gte(gain.x, gain.y)


func test_points_cannot_pass_the_top_and_a_bad_plan_spends_nothing() -> void:
	var too_many: int = HeroAttributes.MAX_LEVEL - HeroAttributes.START_LEVEL + 1

	_combat.unspent_points = too_many

	assert_false(_combat.spend_points({STRENGTH: too_many}))
	assert_eq(_combat.unspent_points, too_many, "nothing spent")
	assert_eq(_combat.attributes.level_of(STRENGTH), HeroAttributes.START_LEVEL)


func _raise(stat: HeroAttributes.Stat, times: int) -> void:
	_combat.unspent_points += times
	assert_true(_combat.spend_points({stat: times}))


## A sword cut of the hero (energy of a hand blow).
func _hand_blow() -> Impact:
	return Impact.new(Vector3.ZERO, Vector3.FORWARD, 1.0, 60.0)
