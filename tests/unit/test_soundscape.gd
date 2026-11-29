extends GutTest

const DAY: float = 1.0
const NIGHT: float = 0.0


func test_the_town_plays_its_own_music_by_day() -> void:
	assert_eq(Soundscape.mood_for(true, DAY, false), Soundscape.Mood.TOWN)


func test_outside_the_town_plays_the_exploration_music() -> void:
	assert_eq(Soundscape.mood_for(false, DAY, false), Soundscape.Mood.WILDS)


func test_night_wins_over_town_and_wilds() -> void:
	assert_eq(Soundscape.mood_for(true, NIGHT, false), Soundscape.Mood.NIGHT)
	assert_eq(Soundscape.mood_for(false, NIGHT, false), Soundscape.Mood.NIGHT)


func test_a_fight_wins_over_everything() -> void:
	assert_eq(Soundscape.mood_for(true, NIGHT, true), Soundscape.Mood.BATTLE)
	assert_eq(Soundscape.mood_for(false, DAY, true), Soundscape.Mood.BATTLE)


func test_ambience_is_the_town_inside_and_meadow_or_crickets_outside() -> void:
	var town: Dictionary = Soundscape.layer_weights_for(true, DAY)
	var noon: Dictionary = Soundscape.layer_weights_for(false, DAY)
	var midnight: Dictionary = Soundscape.layer_weights_for(false, NIGHT)

	assert_eq(town[Soundscape.Layer.TOWN], 1.0)
	assert_eq(town[Soundscape.Layer.MEADOW], 0.0)
	assert_eq(noon[Soundscape.Layer.MEADOW], 1.0)
	assert_eq(noon[Soundscape.Layer.NIGHT], 0.0)
	assert_eq(midnight[Soundscape.Layer.NIGHT], 1.0)
	assert_eq(midnight[Soundscape.Layer.TOWN], 0.0)


func test_a_cast_spell_switches_to_the_fight_music_and_it_fades_back() -> void:
	var soundscape: Soundscape = Soundscape.new()
	var spell: ExplosionSpell = ExplosionSpell.new()
	var caster: SpellCaster = SpellCaster.new()

	caster.explosion_spell = spell
	add_child_autofree(soundscape)
	autofree(spell)
	autofree(caster)
	soundscape.listen_to_spells(caster)
	spell.released.emit(1000.0)
	soundscape._process(0.1)

	assert_eq(soundscape.mood, Soundscape.Mood.BATTLE)

	soundscape._process(Soundscape.BATTLE_SECONDS)
	soundscape._process(0.1)

	assert_eq(soundscape.mood, Soundscape.Mood.TOWN, "no listener counts as being in town")


func test_the_wind_blows_everywhere_but_softer_inside_the_walls() -> void:
	var town: Dictionary = Soundscape.layer_weights_for(true, DAY)
	var midnight: Dictionary = Soundscape.layer_weights_for(false, NIGHT)

	assert_eq(midnight[Soundscape.Layer.WIND], 1.0)
	assert_almost_eq(town[Soundscape.Layer.WIND], Soundscape.TOWN_WIND_SHARE, 0.001)


func test_only_the_giant_explosion_brings_the_orchestral_stinger() -> void:
	assert_true(Soundscape.plays_stinger_for(ExplosionSpell.MAX_BOOM_ENERGY))
	assert_false(Soundscape.plays_stinger_for(ExplosionSpell.MAX_BOOM_ENERGY - 1.0))


func test_the_giant_blast_plays_the_stinger_and_starts_the_fight_music() -> void:
	var soundscape: Soundscape = Soundscape.new()
	var spell: ExplosionSpell = ExplosionSpell.new()
	var caster: SpellCaster = SpellCaster.new()
	var impact: Impact = Impact.new(
		Vector3.ZERO, Vector3.DOWN, 10.0, ExplosionSpell.MAX_BOOM_ENERGY
	)

	soundscape.stinger = AudioStreamWAV.new()
	caster.explosion_spell = spell
	add_child_autofree(soundscape)
	autofree(spell)
	autofree(caster)
	soundscape.listen_to_spells(caster)
	spell.blasted.emit(impact)
	soundscape._process(0.1)

	assert_eq(soundscape.mood, Soundscape.Mood.BATTLE)


func test_the_shipped_soundscape_has_calls_wind_water_and_stinger() -> void:
	var audio: Node = load("res://features/audio/world_audio.tscn").instantiate()
	var soundscape: Soundscape = audio.get_node("Soundscape")
	var water: WaterVoices = audio.get_node("WaterVoices")

	autofree(audio)

	assert_gt(soundscape.bird_calls.size(), 3)
	assert_gt(soundscape.owl_calls.size(), 0)
	assert_not_null(soundscape.stinger)
	assert_true(soundscape.ambience_by_layer.has(Soundscape.Layer.WIND))
	assert_eq(water.sound_by_kind.size(), 2)
