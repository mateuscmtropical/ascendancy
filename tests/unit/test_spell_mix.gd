extends GutTest
## A mixagem das magias: o que abaixa, cala ou tem teto para o estouro sair por cima de tudo.


## O dono, 20/12: "não é aquele som majestoso e estrondoso". O estouro já tocava no teto, mas a
## carga também: nada crescia. E cada dB acima do teto o limitador do Master corta.
func test_the_blast_stands_above_its_own_charge_without_crushing_the_limiter() -> void:
	var fireball_db: float = (
		lerpf(
			Destruction.QUIET_VOLUME_DB,
			Destruction.LOUD_VOLUME_DB,
			Destruction.loudness_of(FireballSpell.MAX_ENERGY)
		)
		+ Fireball.BOOM_BOOST_DB
	)

	for boom_db: float in [ExplosionSpell.MAX_BOOM_VOLUME_DB, DragonSpell.BOOM_DB, fireball_db]:
		assert_between(boom_db, 3.0, 4.0)

	assert_lt(ExplosionSpell.CHARGE_LOUD_DB, ExplosionSpell.MAX_BOOM_VOLUME_DB - 12.0)
	assert_lt(ExplosionSpell.SEAL_LOUD_DB, ExplosionSpell.MAX_BOOM_VOLUME_DB - 7.0)


func test_the_dragon_falls_silent_before_its_blast() -> void:
	var roar_ends: float = DragonClock.ATTACK_ROAR_FROM + DragonSpell.ATTACK_ROAR.get_length()

	assert_between(DragonClock.IMPACT_AT - roar_ends, 0.25, 0.3)


func test_only_the_full_fireball_lowers_the_music_and_the_ambience() -> void:
	var hearing: FireballHearing = add_child_autofree(FireballHearing.new())
	var spell: FireballSpell = autofree(FireballSpell.new())

	hearing.listen_to(spell)
	spell.exploded.emit(_impact(FireballSpell.energy_for(1.0)))
	assert_false(_dips_on(&"Music") > 0, "a medium one changes nothing")

	spell.exploded.emit(_impact(FireballSpell.MAX_ENERGY))
	spell.exploded.emit(_impact(FireballSpell.MAX_ENERGY))
	assert_eq(_dips_on(&"Music"), 1)
	assert_eq(_dips_on(&"Ambient"), 1)
	assert_eq(FireballHearing.dip_db_at(0.9), FireballHearing.DIP_DB)
	assert_eq(FireballHearing.dip_db_at(2.2), 0.0)

	hearing._process(FireballHearing.HOLD_SECONDS + FireballHearing.RETURN_SECONDS)
	assert_false(_dips_on(&"Music") > 0)
	assert_false(_dips_on(&"Ambient") > 0)


func _impact(energy: float) -> Impact:
	return Impact.new(Vector3.ZERO, Vector3.DOWN, 10.0, energy)


## Quantos abaixadores de volume estão no barramento.
func _dips_on(bus: StringName) -> int:
	var bus_index: int = AudioServer.get_bus_index(bus)
	var count: int = 0

	for effect_index in AudioServer.get_bus_effect_count(bus_index):
		count += int(AudioServer.get_bus_effect(bus_index, effect_index) is AudioEffectAmplify)

	return count
