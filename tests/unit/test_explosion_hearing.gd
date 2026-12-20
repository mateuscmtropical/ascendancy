extends GutTest

const FULL: float = ExplosionSpell.MAX_ENERGY
const MEDIUM: float = 1500.0
const FRAME: float = 1.0 / 60.0


func test_music_and_ambience_fade_with_the_charge_and_only_go_silent_near_full() -> void:
	assert_eq(ExplosionHearing.duck_db_for(0.0), 0.0)
	assert_gt(ExplosionHearing.duck_db_for(0.3), -4.0, "a short charge takes little away")
	assert_between(ExplosionHearing.duck_db_for(0.5), -15.0, -5.0)
	assert_lt(ExplosionHearing.duck_db_for(0.9), -40.0)
	assert_eq(ExplosionHearing.duck_db_for(1.0), ExplosionHearing.DUCK_FLOOR_DB)


func test_only_the_full_charge_goes_silent_and_only_after_its_hush_starts() -> void:
	assert_eq(ExplosionHearing.hush_db_at(0.1, FULL), 0.0)
	assert_eq(ExplosionHearing.hush_db_at(0.2, FULL), ExplosionHearing.SILENT_DB)
	assert_eq(ExplosionHearing.hush_db_at(0.39, FULL), ExplosionHearing.SILENT_DB)
	assert_between(ExplosionHearing.hush_db_at(0.3, MEDIUM), ExplosionHearing.HUSH_DIP_DB, -1.0)
	assert_eq(ExplosionHearing.hush_db_at(0.1, MEDIUM), 0.0)


func test_the_silence_window_ends_before_the_blast_lands() -> void:
	var silence: float = ExplosionSpell.HUSH_SECONDS - ExplosionHearing.HUSH_START_SECONDS

	assert_almost_eq(silence, 0.5, 0.001, "half a second of nothing before the blast")


func test_the_full_blast_muffle_opens_from_600_hz_to_open_in_8_s_slow_first() -> void:
	var at_start: float = ExplosionHearing.muffle_cutoff_at(0.0, FULL)
	var at_two: float = ExplosionHearing.muffle_cutoff_at(2.0, FULL)
	var at_four: float = ExplosionHearing.muffle_cutoff_at(4.0, FULL)
	var at_six: float = ExplosionHearing.muffle_cutoff_at(6.0, FULL)
	var at_end: float = ExplosionHearing.muffle_cutoff_at(8.0, FULL)

	assert_almost_eq(at_start, ExplosionHearing.MUFFLE_START_HZ, 0.1)
	assert_lt(at_two, 1000.0, "still dull two seconds later")
	assert_lt(at_four, 2500.0)
	assert_between(at_six, at_four, at_end)
	assert_almost_eq(at_end, ExplosionHearing.OPEN_HZ, 1.0)
	assert_eq(ExplosionHearing.muffle_seconds_for(FULL), ExplosionHearing.MUFFLE_SECONDS)


func test_weaker_blasts_muffle_shorter_and_more_open() -> void:
	var weak: float = ExplosionSpell.MIN_ENERGY

	assert_lt(ExplosionHearing.muffle_seconds_for(MEDIUM), 2.1)
	assert_lt(
		ExplosionHearing.muffle_seconds_for(weak), ExplosionHearing.muffle_seconds_for(MEDIUM)
	)
	assert_gt(ExplosionHearing.muffle_cutoff_at(0.0, MEDIUM), 2000.0)
	assert_almost_eq(
		ExplosionHearing.muffle_cutoff_at(0.0, weak), ExplosionHearing.WEAK_MUFFLE_START_HZ, 0.1
	)


func test_the_music_waits_five_seconds_after_the_full_blast_then_returns_in_three() -> void:
	var held: float = ExplosionHearing.DUCK_FLOOR_DB

	assert_eq(ExplosionHearing.music_db_after_blast(held, 4.9, FULL), held)
	assert_between(ExplosionHearing.music_db_after_blast(held, 6.5, FULL), held, 0.0)
	assert_eq(ExplosionHearing.music_db_after_blast(held, 8.0, FULL), 0.0)
	assert_eq(ExplosionHearing.music_db_after_blast(-6.0, 3.0, MEDIUM), 0.0, "no wait below full")


func test_the_charge_ducks_the_ambient_bus_and_the_music() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]

	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.charge_started.emit()
	hearing._process(FRAME)

	assert_eq(hearing.music_duck_db(), ExplosionHearing.DUCK_FLOOR_DB)
	assert_eq(hearing.ambient_db(), ExplosionHearing.DUCK_FLOOR_DB)
	assert_eq(hearing.effects_db(), 0.0, "the charge itself stays loud")
	assert_true(_bus_has(&"Ambient", "AudioEffectAmplify"))
	assert_false(_bus_has(&"Effects", "AudioEffectAmplify"))


func test_the_full_charge_goes_silent_on_every_bus_until_the_blast() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]

	_charge_and_release(hearing, spell, FULL)
	hearing._process(0.1)

	assert_eq(hearing.effects_db(), 0.0)

	hearing._process(0.12)

	assert_eq(hearing.effects_db(), ExplosionHearing.SILENT_DB)
	assert_eq(hearing.ambient_db(), ExplosionHearing.SILENT_DB)
	assert_true(_bus_has(&"Effects", "AudioEffectAmplify"))
	assert_true(_bus_has(&"Music", "AudioEffectAmplify"))

	spell.blasted.emit(_impact(FULL))
	hearing._process(FRAME)

	assert_eq(hearing.effects_db(), 0.0, "the world comes back with the blast")
	assert_false(_bus_has(&"Effects", "AudioEffectAmplify"))


func test_a_smaller_charge_only_dips_before_its_blast() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]

	_charge_and_release(hearing, spell, MEDIUM)
	hearing._process(0.3)

	assert_between(hearing.effects_db(), ExplosionHearing.HUSH_DIP_DB, -1.0)


func test_the_blast_muffles_the_world_then_removes_its_filters() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]

	_charge_and_release(hearing, spell, FULL)
	spell.blasted.emit(_impact(FULL))
	hearing._process(FRAME)

	assert_true(hearing.is_muffling())
	assert_lt(hearing.cutoff_hz(), 700.0)
	assert_true(_bus_has(&"Ambient", "AudioEffectLowPassFilter"))
	assert_true(_bus_has(&"Effects", "AudioEffectLowPassFilter"))
	assert_true(_bus_has(&"Music", "AudioEffectLowPassFilter"))

	hearing._process(ExplosionHearing.MUFFLE_SECONDS)

	assert_false(hearing.is_muffling())
	assert_false(_bus_has(&"Effects", "AudioEffectLowPassFilter"))
	assert_false(_bus_has(&"Music", "AudioEffectLowPassFilter"))


func test_a_second_blast_restarts_the_muffle_without_stacking_filters() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]

	spell.blasted.emit(_impact(FULL))
	hearing._process(4.0)
	spell.blasted.emit(_impact(FULL))
	hearing._process(FRAME)

	assert_lt(hearing.cutoff_hz(), 700.0)
	assert_eq(_bus_count_of(&"Effects", "AudioEffectLowPassFilter"), 1)


func test_the_ears_ring_only_after_the_full_blast() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]

	spell.blasted.emit(_impact(MEDIUM))
	hearing._process(0.5)

	assert_false(hearing._tinnitus_player.playing)

	spell.blasted.emit(_impact(FULL))
	hearing._process(0.2)

	assert_false(hearing._tinnitus_player.playing, "the ringing waits a moment")

	hearing._process(0.15)

	assert_true(hearing._tinnitus_player.playing)
	assert_eq(hearing._tinnitus_player.bus, ExplosionHearing.BLAST_BUS)


func test_a_fizzled_charge_brings_the_sound_back_in_a_second() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]

	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.charge_started.emit()
	hearing._process(FRAME)
	spell.fizzled.emit()
	hearing._process(0.5)

	assert_between(hearing.ambient_db(), ExplosionHearing.DUCK_FLOOR_DB, -1.0)

	hearing._process(0.6)

	assert_eq(hearing.ambient_db(), 0.0)
	assert_eq(hearing.phase, ExplosionHearing.Phase.IDLE)
	assert_false(_bus_has(&"Ambient", "AudioEffectAmplify"))


func test_the_timeline_runs_on_real_time_through_the_hit_stop() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]
	var scale: float = 0.05

	_charge_and_release(hearing, spell, FULL)
	Engine.time_scale = scale
	hearing._process(0.25 * scale)
	Engine.time_scale = 1.0

	assert_eq(hearing.effects_db(), ExplosionHearing.SILENT_DB, "0.25 real seconds went by")


func test_the_blast_bus_follows_the_effects_volume() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var effects: int = AudioServer.get_bus_index(&"Effects")
	var blast: int = AudioServer.get_bus_index(ExplosionHearing.BLAST_BUS)
	var before: float = AudioServer.get_bus_volume_db(effects)

	AudioServer.set_bus_volume_db(effects, -9.0)
	hearing._process(FRAME)

	assert_eq(ExplosionHearing.boom_bus(), ExplosionHearing.BLAST_BUS)
	assert_eq(AudioServer.get_bus_send(blast), &"Master")
	assert_almost_eq(AudioServer.get_bus_volume_db(blast), -9.0, 0.01)

	AudioServer.set_bus_volume_db(effects, before)


func test_the_full_charge_bolt_has_no_thunder_inside_the_silence() -> void:
	assert_eq(ExplosionSpell.strike_sound_for(FULL), ExplosionSpell.FULL_STRIKE_SOUND)
	assert_eq(ExplosionSpell.strike_sound_for(MEDIUM), ExplosionSpell.STRIKE_SOUND)
	assert_lt(
		ExplosionSpell.FULL_STRIKE_SOUND.get_length(), ExplosionHearing.HUSH_START_SECONDS + 0.01
	)


func test_the_full_blast_roars_for_eight_seconds() -> void:
	assert_gt(ExplosionSpell.MAX_BOOM_SOUND.get_length(), 8.5)


func test_the_held_full_charge_loops_its_last_second() -> void:
	var charge: AudioStreamWAV = ExplosionSpell.CHARGE_SOUND

	assert_eq(charge.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_almost_eq(
		float(charge.loop_begin) / charge.mix_rate, ExplosionSpell.FULL_CHARGE_SECONDS, 0.001
	)


## Cala de vez só no instante antes da batida, no tempo do jogo: com a roda de itens aberta (tudo
## lento) o silêncio vinha segundos antes.
func test_the_hush_waits_for_the_dragon_to_strike() -> void:
	var hearing: ExplosionHearing = add_child_autofree(ExplosionHearing.new())
	var spell: DragonSpell = autofree(DragonSpell.new())

	hearing.set_process(false)
	hearing.listen_to(spell)
	spell.is_charging = true
	spell.charge_seconds = DragonSpell.CAST_SECONDS
	spell.charge_started.emit()
	hearing._process(0.1)
	assert_almost_eq(hearing.effects_db(), DragonSpell.CAST_DIP_DB, 0.01)

	spell.released.emit(DragonSpell.ENERGY)
	Engine.time_scale = 0.2
	hearing._process(DragonClock.IMPACT_AT - 1.0)
	Engine.time_scale = 1.0
	assert_gt(hearing.effects_db(), ExplosionHearing.SILENT_DB, "still raining")
	hearing._process(0.95)
	assert_eq(hearing.effects_db(), ExplosionHearing.SILENT_DB)

	spell.blasted.emit(_impact(DragonSpell.ENERGY))
	assert_true(hearing.is_muffling())


## Recomeçar a carga logo depois do estrondo trazia a música de volta de uma vez.
func test_a_new_charge_does_not_snap_the_music_back() -> void:
	var setup: Array = _hearing_with_spell()
	var hearing: ExplosionHearing = setup[0]
	var spell: ExplosionSpell = setup[1]
	var before: float

	_charge_and_release(hearing, spell, FULL)
	spell.blasted.emit(_impact(FULL))
	hearing._process(1.0)
	before = hearing.music_duck_db()
	spell.charge_seconds = 0.0
	spell.charge_started.emit()
	hearing._process(FRAME)

	assert_lt(before, -20.0)
	assert_almost_eq(hearing.music_duck_db(), before, 3.0)


func _hearing_with_spell() -> Array:
	var hearing: ExplosionHearing = ExplosionHearing.new()
	var spell: ExplosionSpell = ExplosionSpell.new()

	autofree(spell)
	add_child_autofree(hearing)
	hearing.listen_to(spell)

	return [hearing, spell]


func _charge_and_release(hearing: ExplosionHearing, spell: ExplosionSpell, energy: float) -> void:
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.charge_started.emit()
	hearing._process(FRAME)
	spell.released.emit(energy)


func _impact(energy: float) -> Impact:
	return Impact.new(Vector3.ZERO, Vector3.DOWN, 10.0, energy)


func _bus_has(bus: StringName, effect_class: String) -> bool:
	return _bus_count_of(bus, effect_class) > 0


func _bus_count_of(bus: StringName, effect_class: String) -> int:
	var bus_index: int = AudioServer.get_bus_index(bus)
	var count: int = 0

	for effect_index in AudioServer.get_bus_effect_count(bus_index):
		if AudioServer.get_bus_effect(bus_index, effect_index).get_class() == effect_class:
			count += 1

	return count
