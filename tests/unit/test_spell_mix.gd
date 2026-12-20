extends GutTest
## A mixagem das magias: o que abaixa, cala ou tem teto para o estouro sair por cima de tudo.

const BOOM_PATH: String = "res://art/audio/explosion_boom_%d.wav"
## O estouro que não é cheio antes de 20/12: quão alto cada arquivo era (_loudness_db) e o reforço.
const OLD_BOOM_DB: Array[float] = [-14.5, -15.6, -14.6]
const OLD_BOOST_DB: float = 8.0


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


## A explosão que não é cheia toca longe do teto: mexer no arquivo, no reforço ou no alcance dela
## não pode deixá-la mais baixa do que já foi, nem uma variante sumir perto das outras.
func test_the_partial_blast_is_louder_than_it_was_and_even_between_variants() -> void:
	var boosts: Array[float] = []
	var now: Array[float] = []

	for energy: float in [600.0, 1100.0, 1700.0, 2300.0]:
		boosts.append(_boost_at_the_target(energy))

	for variant: int in [1, 2, 3]:
		now.append(_loudness_db(AudioStreamWAV.load_from_file(BOOM_PATH % variant)) + boosts.min())
		assert_gt(now[-1], OLD_BOOM_DB[variant - 1] + OLD_BOOST_DB + 2.5, "variant %d" % variant)

	assert_lt(now.max() - now.min(), 0.5)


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


## Quantos dB o estouro dessa energia chega acima de um estrondo comum igual, a FULL_CAST_DISTANCE.
func _boost_at_the_target(energy: float) -> float:
	var spell: ExplosionSpell = autofree(ExplosionSpell.new())
	var plain: AudioStreamPlayer3D
	var boom: AudioStreamPlayer3D

	add_child(spell)
	plain = Destruction.play_sound_at(ExplosionSpell.BOOM_SOUND, Vector3.ZERO, energy, self)
	spell._play_boom(Vector3.ZERO, energy)
	boom = get_tree().root.get_child(-1) as AudioStreamPlayer3D
	plain.queue_free()
	boom.queue_free()

	return _arriving_db(boom) - _arriving_db(plain)


func _arriving_db(player: AudioStreamPlayer3D) -> float:
	var lost_db: float = linear_to_db(player.unit_size / ExplosionSpell.FULL_CAST_DISTANCE)

	return minf(player.volume_db + lost_db, player.max_db)


## Volume médio (dB) dos primeiros 0,6 s de wav (16 bits, um canal) sem o grave que caixa pequena
## não toca.
func _loudness_db(wav: AudioStreamWAV) -> float:
	var samples: int = int(wav.mix_rate * 0.6)
	var low: float = 0.0
	var power: float = 0.0

	for index in samples:
		var sample: float = wav.data.decode_s16(index * 2) / 32768.0

		low += (sample - low) * 0.02
		power += (sample - low) ** 2

	return linear_to_db(sqrt(power / samples))


func _impact(energy: float) -> Impact:
	return Impact.new(Vector3.ZERO, Vector3.DOWN, 10.0, energy)


## Quantos abaixadores de volume estão no barramento.
func _dips_on(bus: StringName) -> int:
	var bus_index: int = AudioServer.get_bus_index(bus)
	var count: int = 0

	for effect_index in AudioServer.get_bus_effect_count(bus_index):
		count += int(AudioServer.get_bus_effect(bus_index, effect_index) is AudioEffectAmplify)

	return count
