extends GutTest

const WINDUP := CreatureVoice.Phase.WINDUP
const STRIKE := CreatureVoice.Phase.STRIKE
const RELEASE := CreatureVoice.Phase.BOWSTRING


func before_each() -> void:
	VoiceBudget.clear()


func after_each() -> void:
	VoiceBudget.clear()


func _guard(role: String, rank: ArmorRank) -> Creature:
	var guard := Creature.new()
	guard.species = Creature.Species.LIVING_ARMOR
	guard.tactics = ArmorTactics.of_role(role)
	guard.tactics.rank = rank
	guard.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(guard)
	guard.set_physics_process(false)
	return guard


func test_each_class_and_the_yard_have_their_own_gait_and_blows() -> void:
	for name: String in ["warrior", "assassin", "archer", "mage", "yard"]:
		var yard := name == "yard"
		var rank := ArmorRank.of(ArmorRank.Grade.RUSTED if yard else ArmorRank.Grade.SWORN)
		var guard := _guard("warrior" if yard else name, rank)
		var gait := guard._body._gait
		var voice := guard._voice
		VoiceBudget.clear()
		assert_true(gait.play_step())
		assert_eq(gait._step_player.stream, KeepSounds.bank(name + "_step"))
		assert_false(gait.play_step(), "the global step budget still applies")
		assert_eq(guard._body._model.fall_sound, KeepSounds.bank("armor_fall"))
		voice.sound(WINDUP)
		voice.sound(STRIKE)
		assert_eq(voice._players[WINDUP].stream, KeepSounds.bank(name + "_ready"))
		assert_eq(voice._players[STRIKE].stream, KeepSounds.bank(name + "_attack"))
		if name == "archer":
			voice.sound(RELEASE)
			assert_eq(voice._players[RELEASE].stream, KeepSounds.bank("release"))
		if name == "warrior":
			guard._artist._begin(&"rim_punch")
			assert_eq(KeepSounds.voice(guard, STRIKE), KeepSounds.bank("bash"))


func test_unranked_suits_still_have_their_original_sounds() -> void:
	var guard := _guard("warrior", null)
	var gait := guard._body._gait
	var voice := guard._voice
	assert_true(gait.play_step())
	assert_eq(gait._step_player.stream, ArmorGait.STEP_SOUND)
	voice.sound(STRIKE)
	assert_eq(voice._players[STRIKE].stream, CreatureVoice.stream_for(guard.species, STRIKE))
	assert_eq(KeepSounds.pick(guard, "guard", BlowSounds.GUARD), BlowSounds.GUARD)
	assert_ne(guard._body._model.fall_sound, KeepSounds.bank("armor_fall"))


func test_the_chest_only_changes_in_the_keep() -> void:
	var yard: KeepYard = add_child_autofree(KeepYard.new())
	yard.add_child(yard._body)
	for place: Node in [self, yard]:
		var chest := Creature.new()
		chest.species = Creature.Species.LOCKJAW
		chest.tactics = LockjawTactics.new()
		chest.ground = func(_x: float, _z: float) -> float: return 0.0
		place.add_child(chest)
		VoiceBudget.clear()
		chest._voice.sound(STRIKE)
		var heard := chest._voice._players[STRIKE].stream
		if place == yard:
			assert_eq(heard, KeepSounds.bank("jaw_attack"))
			chest._artist._begin(&"tongue_round")
			assert_eq(KeepSounds.voice(chest, STRIKE), KeepSounds.bank("jaw_lash"))
		else:
			assert_eq(heard, CreatureVoice.stream_for(chest.species, STRIKE))
		chest.free()


func test_the_orb_and_bolt_carry_the_sound_of_their_shooter() -> void:
	var rank := ArmorRank.of(ArmorRank.Grade.GRAVEBOUND)
	var archer := _guard("archer", rank)
	var mage := _guard("mage", rank)
	var end := Vector3(0, 1, 10)
	var arrow := CreatureArrow.loose(archer, Vector3.UP, end, 100.0)
	var bolt := SoulBolt.dress(arrow, Color.BLUE)
	var orb := ArmorSpells.loose(mage, 100.0, end, Vector3.UP)
	assert_eq(bolt._flight.stream, preload("res://art/audio/keep/bolt.wav"))
	assert_eq(orb._flight.stream, preload("res://art/audio/keep/orb.wav"))
	assert_true(KeepSounds.serves(arrow))
	for loop: AudioStreamWAV in [bolt._flight.stream, orb._flight.stream, KnightVoice.BURNING]:
		assert_eq(loop.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		assert_gt(loop.get_length(), 0.15)
	orb._stop_flight()
	assert_null(orb._flight)
	arrow.free()
	orb.free()


func test_aldric_uses_the_new_banks_including_magic_and_body_contacts() -> void:
	var boss := Boss.new(&"boss_2")
	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(boss)
	boss.set_physics_process(false)
	var voice := boss._voice as KnightVoice
	assert_true(KeepSounds.serves(boss))
	KeepSounds.hurt(boss)
	assert_eq(voice._cue_players[&"hurt"].stream, KeepSounds.bank("knight_hurt"))
	for cue: StringName in KnightVoice.VOLUMES:
		var bank := voice._player_of(cue).stream as AudioStreamRandomizer
		assert_eq(bank, KeepSounds.bank("knight_" + String(cue)))
		assert_gte(
			bank.streams_count,
			5 if cue in [&"step", &"cut_sword", &"cut_daggers", &"ward", &"effort"] else 3
		)
	for sound: AudioStream in [
		KnightPyre.SOUND,
		KnightCrescent.SOUND,
		KnightRift.SOUND,
		KnightStorm.SNAP,
		KnightStorm.STRIKE,
		KnightStorm.THUNDER,
		KnightSwordPost.FLIGHT
	]:
		assert_true(sound.resource_path.begins_with("res://art/audio/keep/"))
	assert_eq(
		KeepSounds.pick(boss, "perfect", BlowSounds.PERFECT_GUARD), KeepSounds.bank("perfect")
	)


func test_every_layered_set_imports_with_distinct_nonempty_takes() -> void:
	var count := 0
	for file in DirAccess.get_files_at("res://art/audio/keep"):
		if not file.ends_with(".tres"):
			continue
		count += 1
		var bank := KeepSounds.bank(file.get_basename()) as AudioStreamRandomizer
		var seen := {}
		assert_gte(bank.streams_count, 3, file)
		for i in bank.streams_count:
			var take := bank.get_stream(i) as AudioStreamWAV
			assert_gt(take.get_length(), 0.1, file)
			assert_eq(take.loop_mode, AudioStreamWAV.LOOP_DISABLED, file)
			var fingerprint := take.data.hex_encode().sha256_text()
			assert_false(seen.has(fingerprint), file)
			seen[fingerprint] = true
	assert_gte(count, 78)
