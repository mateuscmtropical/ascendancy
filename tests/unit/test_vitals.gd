extends GutTest
## Vida, mana e estamina: dano da energia, gasto, cansaço, volta sozinha e morte.

const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const MANA: Vitals.Pool = Vitals.Pool.MANA
const STAMINA: Vitals.Pool = Vitals.Pool.STAMINA

var _vitals: Vitals


func before_each() -> void:
	_vitals = Vitals.new()
	_vitals.max_by_pool = {HEALTH: 200.0, MANA: 100.0, STAMINA: 100.0}
	_vitals.regen_by_pool = {HEALTH: 2.0, MANA: 4.0, STAMINA: 30.0}
	_vitals.regen_delay_by_pool = {HEALTH: 6.0, MANA: 0.0, STAMINA: 0.8}
	add_child_autofree(_vitals)


func test_blow_energy_hurts_in_full_and_spell_energy_is_tamed() -> void:
	assert_almost_eq(Vitals.damage_from_energy(50.0), 50.0, 0.01)
	assert_almost_eq(Vitals.damage_from_energy(200.0), 110.0, 0.01)
	assert_almost_eq(Vitals.damage_from_energy(3000.0), 390.0, 0.01)


func test_mana_needs_the_whole_cost() -> void:
	assert_true(_vitals.spend(MANA, 60.0))
	assert_false(_vitals.spend(MANA, 60.0), "só sobraram 40")
	assert_almost_eq(_vitals.value(MANA), 40.0, 0.01)


func test_the_blow_that_empties_stamina_still_lands_then_tires_until_recovered() -> void:
	assert_true(_vitals.spend(STAMINA, 90.0))
	assert_true(_vitals.spend(STAMINA, 30.0), "o último golpe sai mesmo sem barra inteira")
	assert_true(_vitals.is_tired())
	assert_false(_vitals.spend(STAMINA, 1.0), "cansado não golpeia")

	_vitals._process(0.8 + Vitals.TIRED_RECOVERY / 30.0 + 0.1)

	assert_false(_vitals.is_tired(), "voltou a %s" % Vitals.TIRED_RECOVERY)


func test_health_waits_before_coming_back() -> void:
	_vitals.take_damage(50.0)
	_vitals._process(5.0)

	assert_almost_eq(_vitals.value(HEALTH), 150.0, 0.01, "ainda no tempo de espera")

	_vitals._process(2.0)

	assert_gt(_vitals.value(HEALTH), 150.0)


func test_death_is_told_once_and_stops_everything() -> void:
	watch_signals(_vitals)
	_vitals.take_damage(500.0)
	_vitals.take_damage(10.0)

	assert_signal_emit_count(_vitals, "died", 1)
	assert_true(_vitals.is_dead())
	assert_false(_vitals.spend(MANA, 1.0))


func test_a_new_level_raises_the_tops_and_keeps_the_filled_share() -> void:
	_vitals.take_damage(100.0)
	_vitals.scale_maximums(1.1)

	assert_almost_eq(_vitals.maximum(HEALTH), 220.0, 0.01)
	assert_almost_eq(_vitals.value(HEALTH), 110.0, 0.01)


func test_vitals_idles_when_nothing_can_regenerate_and_wakes_on_every_change() -> void:
	var mob_vitals: Vitals = Vitals.new()

	mob_vitals.max_by_pool = {HEALTH: 100.0}
	add_child_autofree(mob_vitals)

	assert_false(mob_vitals.is_processing(), "bicho sem regeneração nasce parado")
	mob_vitals.take_damage(20.0)
	assert_false(mob_vitals.is_processing(), "bicho ferido sem regeneração segue parado")

	assert_false(_vitals.is_processing(), "jogador cheio fica parado")

	_vitals.take_damage(30.0)
	assert_true(_vitals.is_processing(), "dano religa a regeneração")

	_vitals._process(30.0)
	assert_false(_vitals.is_processing(), "voltou ao máximo: para de novo")

	_vitals.spend(MANA, 20.0)
	assert_true(_vitals.is_processing(), "gasto de mana religa")

	_vitals.refill()
	assert_false(_vitals.is_processing(), "refill para de novo")

	_vitals.set_bonus(HEALTH, 50.0)
	assert_true(_vitals.is_processing(), "bônus que sobe o máximo religa")

	_vitals.take_damage(999.0)
	assert_false(_vitals.is_processing(), "morto para")
