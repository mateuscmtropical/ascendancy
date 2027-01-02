extends GutTest
## Tests all six new Aldric's Dungeon & combat sound families: living armor footsteps (with
## VoiceBudget), organic body fall thuds vs armor fall crash, shield raise, weapon draw/sheath,
## arcane orb & soul bolt flight loops, and QuickUseWheel drink vs eat cues.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const FIRST_POINT: Vector2 = Vector2(0.0, -RadialDial.AIM_REACH)


func before_each() -> void:
	VoiceBudget.clear()


func after_each() -> void:
	VoiceBudget.clear()
	Engine.time_scale = 1.0


func test_all_new_randomizers_and_flight_loops_load_cleanly() -> void:
	var sets: Dictionary[String, int] = {
		"res://art/audio/creatures/armor_step.tres": 4,
		"res://art/audio/creatures/body_fall.tres": 3,
		"res://art/audio/blows/shield_raise.tres": 3,
		"res://art/audio/blows/weapon_draw.tres": 2,
		"res://art/audio/blows/weapon_sheath.tres": 2,
	}

	for path: String in sets:
		var randomizer: AudioStreamRandomizer = load(path) as AudioStreamRandomizer

		assert_not_null(randomizer, path)
		assert_eq(randomizer.streams_count, sets[path], path)

		for index in randomizer.streams_count:
			var wav: AudioStreamWAV = randomizer.get_stream(index) as AudioStreamWAV

			assert_not_null(wav, "%s stream %d" % [path, index])
			assert_gt(wav.data.size(), 0, "%s stream %d has audio" % [path, index])

	for loop_path: String in [
		"res://art/audio/arcane_flight.wav", "res://art/audio/bolt_flight.wav"
	]:
		var loop_wav: AudioStreamWAV = load(loop_path) as AudioStreamWAV

		assert_not_null(loop_wav, loop_path)
		assert_eq(
			loop_wav.loop_mode,
			AudioStreamWAV.LOOP_FORWARD,
			"%s imports with forward loop enabled" % loop_path
		)
		assert_gt(loop_wav.data.size(), 0, loop_path)

	for ui_path: String in [
		"res://art/audio/ui/consume_drink.wav", "res://art/audio/ui/consume_eat.wav"
	]:
		var ui_wav: AudioStreamWAV = load(ui_path) as AudioStreamWAV

		assert_not_null(ui_wav, ui_path)
		assert_gt(ui_wav.data.size(), 0, ui_path)


func test_living_armor_footsteps_play_on_effects_bus_and_respect_voice_budget() -> void:
	var body_a: CreatureBody = _armor_body()
	var body_b: CreatureBody = _armor_body()
	var gait_a: ArmorGait = ArmorGait.of_role(ArmorTactics.WARRIOR, body_a)
	var gait_b: ArmorGait = ArmorGait.of_role(ArmorTactics.WARRIOR, body_b)

	assert_true(gait_a.play_step(), "first step claims the global armor_step channel")
	assert_not_null(gait_a._step_player)
	assert_eq(gait_a._step_player.stream, ArmorGait.STEP_SOUND)
	assert_eq(gait_a._step_player.bus, Destruction.SOUND_BUS)
	assert_false(gait_b.play_step(), "second armor within budget gap stays silent")

	VoiceBudget.clear()
	assert_true(gait_b.play_step(), "plays again once the voice budget window passes")


func test_body_fall_plays_for_organic_creatures_and_hero_while_armor_keeps_crash() -> void:
	var bandit: CreatureBody = CreatureBody.new()
	var armor: CreatureBody = _armor_body()
	var bandit_player: AudioStreamPlayer3D
	var armor_player: AudioStreamPlayer3D
	var hero_host: Node = Node.new()
	var hero_player: AudioStreamPlayer

	bandit.build(Creature.Species.BANDIT, false)
	add_child_autofree(bandit)
	add_child_autofree(hero_host)

	bandit_player = CreatureBodyTables.sound_the_fall(bandit, bandit._model)
	assert_not_null(bandit_player)
	assert_eq(bandit_player.stream, CreatureBodyTables.BODY_FALL_SOUND)
	assert_eq(bandit_player.bus, Destruction.SOUND_BUS)
	bandit_player.free()

	armor_player = CreatureBodyTables.sound_the_fall(armor, armor._model)
	assert_not_null(armor_player)
	assert_ne(armor_player.stream, CreatureBodyTables.BODY_FALL_SOUND)
	assert_true(armor_player.stream.resource_path.contains("armor_fall"))
	armor_player.free()

	hero_player = GearSounds.play_hero_fall(hero_host)
	assert_not_null(hero_player)
	assert_eq(hero_player.stream, GearSounds.BODY_FALL)
	assert_eq(hero_player.bus, GearSounds.BUS)
	assert_almost_eq(hero_player.pitch_scale, GearSounds.HERO_FALL_PITCH, 0.001)


func test_shield_raise_plays_only_when_entering_guard() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var raised: Array[AudioStream]

	hands.set_armed(true)
	hands._block(true)
	raised = _gear_streams(hands, GearSounds.SHIELD_RAISE)
	assert_eq(raised.size(), 1, "raising shield plays once")

	hands._block(true)
	assert_eq(
		_gear_streams(hands, GearSounds.SHIELD_RAISE).size(),
		1,
		"holding guard does not retrigger shield raise"
	)

	hands._block(false)
	assert_eq(
		_gear_streams(hands, GearSounds.SHIELD_RAISE).size(),
		1,
		"lowering guard does not play shield raise"
	)


func test_weapon_draw_sheath_and_grip_sounds_wire_through_weapon_hands() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = player.get_node("WeaponHands")
	var host: Node = Node.new()

	add_child_autofree(host)
	assert_eq(GearSounds.play_switch(host, true).stream, GearSounds.WEAPON_DRAW)
	assert_eq(GearSounds.play_switch(host, false).stream, GearSounds.WEAPON_SHEATH)
	assert_eq(GearSounds.play_grip_if(host, true).stream, GearSounds.WEAPON_DRAW)
	assert_null(GearSounds.play_grip_if(host, false))

	hands.toggle_drawn()
	assert_eq(_gear_streams(hands, GearSounds.WEAPON_DRAW).size(), 1, "drawing plays draw cue")

	hands._switch.stop()
	hands.set_armed(true)
	hands.toggle_drawn()
	assert_eq(
		_gear_streams(hands, GearSounds.WEAPON_SHEATH).size(), 1, "sheathing plays sheath cue"
	)


func test_arcane_orb_and_soul_bolt_attach_looping_flight_sounds_and_stop_cleanly() -> void:
	var stage: Node3D = add_child_autofree(Node3D.new())
	var orb: ArmorSpells = ArmorSpells.new()
	var orb_two: ArmorSpells = ArmorSpells.new()
	var orb_sound: AudioStreamPlayer3D
	var arrow: CreatureArrow = CreatureArrow.new()
	var bolt: SoulBolt
	var bolt_sound: AudioStreamPlayer3D

	orb.target = Vector3(0.0, 1.0, 10.0)
	orb.energy = 100.0
	stage.add_child(orb)
	orb_sound = orb.get_node_or_null("FlightSound") as AudioStreamPlayer3D
	assert_not_null(orb_sound, "arcane orb starts with FlightSound")
	assert_eq(orb_sound.stream, ArmorSpells.FLIGHT_SOUND)
	assert_eq(orb_sound.bus, Destruction.SOUND_BUS)

	orb_two.target = Vector3(0.0, 1.0, 10.0)
	orb_two.energy = 100.0
	stage.add_child(orb_two)
	assert_null(orb_two.get_node_or_null("FlightSound"), "second orb respects VoiceBudget")

	orb._stop_flight()
	assert_null(orb._flight, "stopping orb clears its flight player")

	VoiceBudget.clear()
	arrow.target = Vector3(0.0, 1.0, 10.0)
	arrow.energy = 100.0
	stage.add_child(arrow)
	bolt = SoulBolt.dress(arrow, Color(0.4, 0.7, 1.0))
	bolt_sound = bolt.get_node_or_null("FlightSound") as AudioStreamPlayer3D
	assert_not_null(bolt_sound, "soul bolt starts with FlightSound")
	assert_eq(bolt_sound.stream, SoulBolt.FLIGHT_SOUND)
	assert_eq(bolt_sound.bus, Destruction.SOUND_BUS)

	var arrow_two: CreatureArrow = CreatureArrow.new()
	var bolt_two: SoulBolt

	arrow_two.target = Vector3(0.0, 1.0, 10.0)
	arrow_two.energy = 100.0
	stage.add_child(arrow_two)
	bolt_two = SoulBolt.dress(arrow_two, Color(0.4, 0.7, 1.0))
	assert_null(bolt_two.get_node_or_null("FlightSound"), "second bolt respects VoiceBudget")

	bolt._stop()
	assert_null(bolt._flight, "stopping soul bolt clears its flight player")


func test_quick_use_wheel_plays_drink_for_potions_and_eat_for_food() -> void:
	var player: PlayerController = _spawn_player()
	var wheel: QuickUseWheel = player.get_node("QuickUseWheel")
	var inventory: Inventory = player.get_node("Inventory")
	var consume_player: AudioStreamPlayer = wheel.get("_consume_player") as AudioStreamPlayer

	assert_true(QuickUseWheel.is_drink(&"health_potion"))
	assert_true(QuickUseWheel.is_drink(&"stamina_potion"))
	assert_true(QuickUseWheel.is_drink(&"mana_potion"))
	assert_false(QuickUseWheel.is_drink(&"bread"))
	assert_false(QuickUseWheel.is_drink(&"bandage"))
	assert_false(QuickUseWheel.is_drink(&"stew"))
	assert_eq(QuickUseWheel.consume_sound_for(&"health_potion"), QuickUseWheel.CONSUME_DRINK_SOUND)
	assert_eq(QuickUseWheel.consume_sound_for(&"bread"), QuickUseWheel.CONSUME_EAT_SOUND)
	assert_eq(consume_player.bus, InventorySounds.BUS)

	inventory.add_item(&"health_potion", 1)
	wheel.press_key()
	wheel.advance(QuickUseWheel.OPEN_HOLD_SECONDS)
	wheel.point(FIRST_POINT)
	wheel.use_selected()
	assert_eq(consume_player.stream, QuickUseWheel.CONSUME_DRINK_SOUND, "potion uses drink cue")

	inventory.add_item(&"bread", 1)
	wheel.press_key()
	wheel.advance(QuickUseWheel.OPEN_HOLD_SECONDS)
	wheel.point(FIRST_POINT)
	wheel.use_selected()
	assert_eq(consume_player.stream, QuickUseWheel.CONSUME_EAT_SOUND, "bread uses eat cue")


func _armor_body() -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.LIVING_ARMOR, false)
	add_child_autofree(body)

	return body


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)

	return player


func _gear_streams(host: Node, expected: AudioStream) -> Array[AudioStream]:
	var found: Array[AudioStream] = []

	for child in host.get_children():
		var audio: AudioStreamPlayer = child as AudioStreamPlayer

		if audio != null and audio.stream == expected:
			found.append(audio.stream)

	return found
