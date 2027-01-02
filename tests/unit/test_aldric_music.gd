extends GutTest
## Verifica o tema musical do Aldric (abertura + laço sem corte, clímax coral na fase 3, coda só
## na vitória, parada na morte do herói e nunca duas músicas tocando juntas).

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const LEDGER_PATH: String = "user://test_aldric_music.cfg"
const RADIUS: float = 12.0

var _soundscape: Soundscape
var _player: PlayerController
var _fight: BossFight
var _real_path: String


func before_each() -> void:
	_real_path = BossLedger.path
	BossLedger.path = LEDGER_PATH
	DirAccess.remove_absolute(LEDGER_PATH)
	_soundscape = Soundscape.new()
	_soundscape.music_by_mood = {
		Soundscape.Mood.TOWN: AudioStreamGenerator.new(),
		Soundscape.Mood.WILDS: AudioStreamGenerator.new(),
		Soundscape.Mood.NIGHT: AudioStreamGenerator.new(),
		Soundscape.Mood.BATTLE: AudioStreamGenerator.new(),
	}
	add_child_autofree(_soundscape)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_player.position = Vector3(0.0, 0.0, 40.0)
	_fight = BossFight.new()
	add_child_autofree(_fight)
	_fight.set_physics_process(false)
	_fight.setup(&"boss_2", Vector3.ZERO, RADIUS, _player)
	_fight.boss.set_physics_process(false)


func after_each() -> void:
	DirAccess.remove_absolute(LEDGER_PATH)
	BossLedger.path = _real_path


func test_aldric_ogg_assets_have_exact_loop_offsets_and_one_shot_coda() -> void:
	var info: Dictionary = BossCatalog.of(&"boss_2")["music"]
	var main_track: AudioStreamOggVorbis = load(info["main"]) as AudioStreamOggVorbis
	var climax: AudioStreamOggVorbis = load(info["climax"]) as AudioStreamOggVorbis
	var coda: AudioStreamOggVorbis = load(info["coda"]) as AudioStreamOggVorbis

	assert_not_null(main_track)
	assert_not_null(climax)
	assert_not_null(coda)
	assert_true(main_track.loop)
	assert_almost_eq(main_track.loop_offset, 19.535, 0.01)
	assert_almost_eq(main_track.get_length(), 85.535, 0.05)
	assert_true(climax.loop)
	assert_almost_eq(climax.loop_offset, 0.75, 0.01)
	assert_almost_eq(climax.get_length(), 42.75, 0.05)
	assert_false(coda.loop)
	assert_gt(coda.get_length(), 8.0)


func test_fight_start_plays_aldric_opening_from_zero_with_single_player() -> void:
	var main_track: AudioStream = _fight._boss_music_part("main")

	_soundscape._resume_by_stream[main_track] = 44.0
	_enter_arena()
	await wait_seconds(BossScore.FADE_OUT_SECONDS + BossScore.FADE_IN_SECONDS + 0.15)

	var active: AudioStreamPlayer = _soundscape._music_players[_soundscape._playing_index]

	assert_same(active.stream, main_track)
	assert_eq(active.bus, &"Music")
	assert_true(active.playing)
	assert_lt(active.get_playback_position(), 2.0, "always starts at the opening, never mid-loop")
	assert_lte(_playing_count(), 1)
	_assert_fight_volume(active)


func test_reentering_before_the_fade_ends_restarts_the_opening() -> void:
	var theme: AudioStream = _fight._boss_music_part("main")

	_enter_arena()
	await wait_seconds(BossScore.FADE_OUT_SECONDS + BossScore.FADE_IN_SECONDS + 0.15)
	var first: AudioStreamPlayer = _soundscape._music_players[_soundscape._playing_index]

	first.seek(30.0)
	assert_gt(first.get_playback_position(), 29.0)
	_player.position = Vector3(0.0, 0.0, RADIUS + BossFight.TAKEN_AWAY + 2.0)
	_fight._physics_process(0.016)
	assert_false(_fight.is_fighting())
	_fight._physics_process(0.016)
	_fight.boss.set_physics_process(false)
	_enter_arena()
	assert_true(_fight.is_fighting())
	await wait_seconds(BossScore.FADE_OUT_SECONDS + BossScore.FADE_IN_SECONDS + 0.15)

	var active: AudioStreamPlayer = _soundscape._music_players[_soundscape._playing_index]

	assert_same(active.stream, theme)
	assert_eq(_playing_count(), 1)
	assert_lt(active.get_playback_position(), 2.0, "a new fight starts at the opening")


func test_a_spell_during_the_same_fight_resumes_the_theme() -> void:
	_enter_arena()
	await wait_seconds(BossScore.FADE_OUT_SECONDS + BossScore.FADE_IN_SECONDS + 0.15)
	_soundscape._music_players[_soundscape._playing_index].seek(30.0)
	_soundscape.spell_theme(AudioStreamGenerator.new(), true)
	await wait_seconds(Soundscape.SUDDEN_FADE_SECONDS + 0.1)
	_soundscape.spell_theme(null)
	await wait_seconds(Soundscape.THEME_OUT_SECONDS + 0.2)

	var active: AudioStreamPlayer = _soundscape._music_players[_soundscape._playing_index]

	assert_same(active.stream, _fight._boss_music_part("main"))
	assert_eq(_playing_count(), 1)
	assert_gte(active.get_playback_position(), 29.0, "the spell did not start another fight")
	await wait_seconds(Soundscape.MUSIC_FADE_IN_SECONDS)
	_assert_fight_volume(active)


func test_phase_three_escalates_to_choral_climax_without_overlap() -> void:
	var climax: AudioStream = _fight._boss_music_part("climax")

	_enter_arena()
	await wait_seconds(BossScore.FADE_OUT_SECONDS + 0.15)
	_fight._on_phase_changed(3)
	await wait_seconds(BossScore.FADE_OUT_SECONDS + BossScore.FADE_IN_SECONDS + 0.15)

	var active: AudioStreamPlayer = _soundscape._music_players[_soundscape._playing_index]

	assert_same(active.stream, climax)
	_assert_fight_volume(active)
	assert_true(active.playing)
	assert_lte(_playing_count(), 1)


func test_hero_death_stops_boss_music_without_coda_and_waking_restores_world() -> void:
	var vitals: Vitals = _player.get_node(^"Vitals")

	_enter_arena()
	await wait_seconds(BossScore.FADE_OUT_SECONDS + 0.15)
	vitals.take_damage(9999.0)
	_fight._physics_process(0.016)
	await wait_seconds(BossScore.FADE_OUT_SECONDS + 0.15)

	assert_null(_soundscape._boss.track)
	assert_eq(_soundscape._boss.gain_db, 0.0)
	assert_null(_soundscape._boss.coda)
	assert_true(_soundscape._boss.is_silent_until_wake)
	assert_eq(_playing_count(), 0, "boss music stops completely on hero death")

	_soundscape.duck_for_fall(false)
	await wait_seconds(Soundscape.MUSIC_FADE_IN_SECONDS * 0.25)
	assert_false(_soundscape._boss.is_silent_until_wake)
	assert_lte(_playing_count(), 1)


func test_victory_plays_coda_once_then_returns_to_world_music() -> void:
	var coda: AudioStream = _fight._boss_music_part("coda")

	_enter_arena()
	await wait_seconds(BossScore.FADE_OUT_SECONDS + 0.15)

	for _hit in 60:
		_fight.boss.vitals.take_damage(9999.0)
		if _fight.boss.state() == Boss.State.VOW:
			BossVow.finish(_fight.boss)

	await wait_seconds(BossScore.CODA_OUT_SECONDS + BossScore.CODA_IN_SECONDS + 0.15)

	var active: AudioStreamPlayer = _soundscape._music_players[_soundscape._playing_index]

	assert_same(active.stream, coda)
	assert_eq(_soundscape._boss.gain_db, 0.0)
	assert_same(_soundscape._boss.coda, coda)
	assert_lte(_playing_count(), 1)

	# World mood changes must not interrupt the victory coda.
	_soundscape.is_indoors = true
	_soundscape._process(0.05)
	assert_same(_soundscape._music_players[_soundscape._playing_index].stream, coda)

	# Finishing the coda restores normal dungeon/world music cleanly.
	_soundscape._on_music_finished(_soundscape._playing_index)
	assert_null(_soundscape._boss.coda)
	await wait_seconds(Soundscape.MUSIC_FADE_OUT_SECONDS + 0.2)
	assert_same(
		_soundscape._music_players[_soundscape._playing_index].stream,
		_soundscape.music_by_mood[Soundscape.Mood.NIGHT]
	)
	assert_lte(_playing_count(), 1)


func test_a_different_boss_keeps_the_original_music_level() -> void:
	_soundscape.start_boss_music(BossFight.MUSIC)
	await wait_seconds(BossScore.FADE_OUT_SECONDS + BossScore.FADE_IN_SECONDS + 0.15)

	var active: AudioStreamPlayer = _soundscape._music_players[_soundscape._playing_index]

	assert_almost_eq(active.volume_db, Soundscape.MUSIC_DB + BossScore.MUSIC_OFFSET_DB, 0.15)


func _assert_fight_volume(active: AudioStreamPlayer) -> void:
	var usual: float = Soundscape.MUSIC_DB + BossScore.MUSIC_OFFSET_DB

	assert_almost_eq(db_to_linear(active.volume_db - usual), 1.2, 0.01)


func _enter_arena() -> void:
	_player.position = Vector3(0.0, 0.0, RADIUS * 0.5)
	_fight._physics_process(0.016)


func _playing_count() -> int:
	return (
		_soundscape
		. _music_players
		. filter(func(player: AudioStreamPlayer) -> bool: return player.playing)
		. size()
	)
