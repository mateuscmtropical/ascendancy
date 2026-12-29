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


func test_any_safe_town_counts_not_only_the_one_of_the_clearing() -> void:
	var soundscape: Soundscape = autofree(Soundscape.new())

	soundscape.listener = autofree(Node3D.new())
	soundscape.combat = autofree(PlayerCombat.new())
	soundscape.combat.is_in_town = true

	assert_true(soundscape._is_in_town())


func test_combat_switches_to_the_action_music_and_peace_brings_it_back() -> void:
	var soundscape: Soundscape = Soundscape.new()
	var combat: PlayerCombat = autofree(PlayerCombat.new())

	combat.vitals = autofree(Vitals.new())
	soundscape.combat = combat
	add_child_autofree(soundscape)
	combat.feel_fight(combat)
	soundscape._process(0.1)

	assert_eq(soundscape.mood, Soundscape.Mood.BATTLE, "hunted by a creature: action music")

	combat._count_down_hunters(PlayerCombat.FIGHT_HOLD_SECONDS + 0.1)
	soundscape._process(0.1)

	assert_eq(soundscape.mood, Soundscape.Mood.TOWN, "no listener counts as being in town")


func test_a_spell_alone_does_not_start_the_action_music() -> void:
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

	assert_eq(soundscape.mood, Soundscape.Mood.TOWN, "only a creature hunting the player is combat")


func test_only_one_music_player_sounds_at_a_time() -> void:
	var soundscape: Soundscape = Soundscape.new()

	soundscape.music_by_mood = {
		Soundscape.Mood.TOWN: AudioStreamGenerator.new(),
		Soundscape.Mood.BATTLE: AudioStreamGenerator.new(),
	}
	add_child_autofree(soundscape)
	await wait_seconds(Soundscape.MUSIC_FADE_IN_SECONDS + 0.2)
	soundscape._play_music(soundscape.music_by_mood[Soundscape.Mood.BATTLE])
	await wait_seconds(Soundscape.MUSIC_FADE_OUT_SECONDS * 0.5)

	var playing: Array = soundscape._music_players.filter(
		func(player: AudioStreamPlayer) -> bool: return player.playing
	)

	assert_lte(playing.size(), 1, "the leaving music is gone before the next one enters")


func test_the_wind_blows_everywhere_but_softer_inside_the_walls() -> void:
	var town: Dictionary = Soundscape.layer_weights_for(true, DAY)
	var midnight: Dictionary = Soundscape.layer_weights_for(false, NIGHT)

	assert_eq(midnight[Soundscape.Layer.WIND], 1.0)
	assert_almost_eq(town[Soundscape.Layer.WIND], Soundscape.TOWN_WIND_SHARE, 0.001)


func test_only_the_giant_explosion_brings_the_orchestral_stinger() -> void:
	assert_true(Soundscape.plays_stinger_for(ExplosionSpell.MAX_BOOM_ENERGY))
	assert_false(Soundscape.plays_stinger_for(ExplosionSpell.MAX_BOOM_ENERGY - 1.0))


func test_the_giant_blast_plays_the_stinger() -> void:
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

	assert_gt(soundscape.stinger_wait(), 0.0, "the chord waits for the music to come back")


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


func test_the_stinger_waits_for_the_music_to_come_back_after_the_giant_blast() -> void:
	var soundscape: Soundscape = Soundscape.new()
	var spell: ExplosionSpell = ExplosionSpell.new()
	var caster: SpellCaster = SpellCaster.new()
	var impact: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 10.0, ExplosionSpell.MAX_ENERGY)

	soundscape.stinger = AudioStreamWAV.new()
	caster.explosion_spell = spell
	add_child_autofree(soundscape)
	autofree(spell)
	autofree(caster)
	soundscape.listen_to_spells(caster)
	spell.blasted.emit(impact)
	soundscape._process(0.1)

	assert_almost_eq(
		soundscape.stinger_wait(), ExplosionHearing.MUSIC_RETURN_DELAY_SECONDS - 0.1, 0.001
	)

	soundscape._process(ExplosionHearing.MUSIC_RETURN_DELAY_SECONDS)

	assert_lt(soundscape.stinger_wait(), 0.0, "played with the music's return")


func test_the_music_players_follow_the_explosion_duck_but_keep_their_crossfade() -> void:
	var soundscape: Soundscape = Soundscape.new()
	var spell: ExplosionSpell = ExplosionSpell.new()
	var caster: SpellCaster = SpellCaster.new()
	var player: AudioStreamPlayer

	caster.explosion_spell = spell
	add_child_autofree(soundscape)
	autofree(spell)
	autofree(caster)
	soundscape.listen_to_spells(caster)
	soundscape._music_tween.kill()
	soundscape._set_music_fade(Soundscape.MUSIC_DB, 0)
	player = soundscape._music_players[0]

	assert_eq(player.volume_db, Soundscape.MUSIC_DB)

	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS * 0.5
	spell.charge_started.emit()
	soundscape.hearing()._process(0.016)
	soundscape._process(0.016)

	assert_almost_eq(
		player.volume_db, Soundscape.MUSIC_DB + ExplosionHearing.duck_db_for(0.5), 0.01
	)
	assert_eq(soundscape._music_fade_db[0], Soundscape.MUSIC_DB)


func test_the_music_keeps_playing_while_the_game_is_paused() -> void:
	var soundscape: Soundscape = Soundscape.new()
	var music: Array[Node] = []

	add_child_autofree(soundscape)
	music = soundscape.get_children().filter(_is_on_the_music_bus)

	assert_false(music.is_empty())
	assert_true(music.all(_plays_while_paused), "inventário aberto pausa o jogo, não a música")


func _is_on_the_music_bus(node: Node) -> bool:
	return node is AudioStreamPlayer and node.bus == &"Music" and node.stream == null


func _plays_while_paused(node: Node) -> bool:
	return node.process_mode == Node.PROCESS_MODE_ALWAYS


func test_the_fall_lowers_the_music_and_waking_brings_it_back() -> void:
	var soundscape: Soundscape = Soundscape.new()

	add_child_autofree(soundscape)
	soundscape.duck_for_fall(true)
	await wait_seconds(Soundscape.FALL_DUCK_SECONDS + 0.1)

	assert_almost_eq(soundscape.fall_duck_db(), Soundscape.FALL_DUCK_DB, 0.01)

	soundscape.duck_for_fall(false)
	await wait_seconds(Soundscape.FALL_RETURN_SECONDS + 0.1)

	assert_almost_eq(soundscape.fall_duck_db(), 0.0, 0.01)


func test_battle_leaves_six_db_more_room_for_impacts_without_changing_the_fade() -> void:
	var soundscape: Soundscape = Soundscape.new()
	add_child_autofree(soundscape)
	soundscape.mood = Soundscape.Mood.BATTLE
	soundscape._set_music_fade(Soundscape.MUSIC_DB, 0)
	assert_eq(soundscape._music_players[0].volume_db, Soundscape.MUSIC_DB - 6.0)
	soundscape.mood = Soundscape.Mood.TOWN
	soundscape._duck_music()
	assert_eq(soundscape._music_players[0].volume_db, Soundscape.MUSIC_DB)


func test_the_theme_of_a_spell_stands_in_front_in_battle_too_and_dies_away_loud() -> void:
	var soundscape: Soundscape = Soundscape.new()
	var theme: AudioStream = EclipseSpell.THEME

	add_child_autofree(soundscape)
	soundscape.mood = Soundscape.Mood.BATTLE
	soundscape.spell_theme(theme, true)

	var player: AudioStreamPlayer = soundscape._music_players[soundscape._playing_index]
	var loud_db: float = Soundscape.MUSIC_DB + Soundscape.THEME_DB

	assert_same(player.stream, theme)
	assert_almost_eq(player.volume_db, loud_db, 0.01)
	assert_true((theme as AudioStreamOggVorbis).loop)
	assert_almost_eq((theme as AudioStreamOggVorbis).loop_offset, 1.7, 0.01)
	soundscape.spell_theme(null)
	assert_almost_eq(player.volume_db, loud_db, 0.01)
