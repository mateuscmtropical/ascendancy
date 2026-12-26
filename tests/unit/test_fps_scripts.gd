extends GutTest
## Invariants for the GDScript CPU optimizations (zero behavior change, idle nodes sleep,
## cached paths and lookups stay exact).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
## The wave of those who wait for the Old Barrow: plays once and ends.
const ENDING_CLIP: StringName = &"ual2/Idle_Rail_Call"
const IRREGULAR_ROUTE: PackedVector3Array = [
	Vector3(0.0, 0.0, 0.0),
	Vector3(17.0, 0.0, 0.0),
	Vector3(24.0, 0.0, 9.0),
	Vector3(3.0, 0.0, 14.0),
]


func test_explored_map_skips_dirtying_when_revisiting_brighter_cells() -> void:
	var map: ExploredMap = ExploredMap.new()
	var origin: Vector2 = Vector2(1200.0, -900.0)
	var nearby: Vector2 = origin + Vector2(25.0, 0.0)

	assert_true(map.reveal_around(origin))
	assert_true(map._has_news, "first visit reveals new cells")
	map._has_news = false

	assert_true(map.reveal_around(nearby))
	assert_true(map._has_news, "moving into fresh ground reveals more cells")
	map._has_news = false

	assert_true(map.reveal_around(origin))
	assert_false(map._has_news, "returning to an already-revealed cell skips GPU upload and save")


func test_explosion_hearing_sleeps_when_idle_and_still_tracks_effects_volume() -> void:
	var hearing: ExplosionHearing = ExplosionHearing.new()
	var spell: ExplosionSpell = ExplosionSpell.new()
	var before_option: int = GameSettings.chosen_option(GameSettings.Setting.EFFECTS_VOLUME)
	var blast_bus: int

	autofree(spell)
	add_child_autofree(hearing)
	hearing.listen_to(spell)

	assert_false(hearing.is_processing(), "idle hearing does not run _process every frame")

	blast_bus = AudioServer.get_bus_index(ExplosionHearing.BLAST_BUS)
	GameSettings.choose(GameSettings.Setting.EFFECTS_VOLUME, 50)
	assert_almost_eq(
		AudioServer.get_bus_volume_db(blast_bus),
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Effects")),
		0.01,
		"blast bus stays synced via GameSettings while sleeping"
	)
	GameSettings.choose(GameSettings.Setting.EFFECTS_VOLUME, before_option)

	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.charge_started.emit()
	assert_true(hearing.is_processing(), "wakes on charge")

	hearing._process(0.05)
	spell.fizzled.emit()
	hearing._process(ExplosionHearing.FIZZLE_RETURN_SECONDS + 0.1)
	assert_false(hearing.is_processing(), "goes back to sleep once quiet")


func test_tavern_lute_only_processes_while_playing() -> void:
	var model: CharacterModel = MODEL_SCENE.instantiate()
	var lute: TavernLute

	model.body_scene = BODY_SCENE
	add_child_autofree(model)
	lute = TavernLute.equip(model)

	assert_false(lute.is_processing(), "stowed lute sleeps")

	lute.set_playing(true)
	assert_true(lute.is_processing(), "playing lute strums")

	lute.set_playing(false)
	assert_false(lute.is_processing(), "stowing puts it back to sleep")


func test_player_idle_helpers_sleep_when_inactive() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var stagger: PlayerStagger
	var hand_charge: HandCharge
	var spell: ExplosionSpell
	var notice: LevelUpNotice

	add_child_autofree(player)
	await wait_process_frames(2)
	stagger = player.get_node("PlayerStagger")
	hand_charge = player.get_node("HandCharge")
	spell = player.get_node("ExplosionSpell")
	notice = player.get_node("LevelUpNotice")

	assert_false(stagger.is_physics_processing(), "stagger sleeps when not staggered")
	assert_false(hand_charge.is_processing(), "hand charge sleeps when idle")
	assert_false(notice._badge_pulse.is_running(), "hidden level badge does not pulse every frame")

	spell.begin_charge()
	assert_true(hand_charge.is_processing(), "hand charge wakes on charge")
	spell.cancel()
	assert_false(hand_charge.is_processing(), "hand charge sleeps after cancel")


func test_villager_whose_clip_ended_rests_on_its_last_pose_without_rebuilding_tracks() -> void:
	var model: CharacterModel = _villager_model()
	var player: AnimationPlayer = model._animation_player
	var skeleton: Skeleton3D
	var last: Array[Transform3D]

	model.play_animation(ENDING_CLIP)
	model._process(player.get_animation(ENDING_CLIP).length * 0.5)
	skeleton = model.skeleton()
	last = _pose_of(skeleton)
	model._process(player.get_animation(ENDING_CLIP).length)

	assert_false(player.is_playing())
	assert_ne(_pose_of(skeleton), last, "the clip did move the body")

	last = _pose_of(skeleton)
	# The engine clears the track list once at the end; doing it every frame was the cost.
	watch_signals(player)

	for frame in 5:
		model._process(0.1)

	assert_signal_not_emitted(player, "caches_cleared")
	assert_eq(_pose_of(skeleton), last)

	player.advance(0.1)
	assert_eq(_pose_of(skeleton), last, "stepping an ended clip would show the same pose")

	model.play_animation(&"ual1/Idle")

	# The first step after play() only starts the clip.
	for frame in 2:
		model._process(0.5)

	assert_ne(_pose_of(skeleton), last, "the next clip plays")


func test_far_creature_whose_clip_ended_does_not_rebuild_tracks() -> void:
	var wolf: Creature = Creature.new()
	var player: AnimationPlayer

	wolf.species = Creature.Species.WOLF
	add_child_autofree(wolf)
	wolf.set_physics_process(false)
	player = wolf._body._animation_player
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(_one_shot_of(player))

	for step in 2:
		player.advance(60.0)

	watch_signals(player)
	wolf._ease._pose_owed = 0.1
	wolf._ease._catch_up()

	assert_false(player.is_playing())
	assert_signal_not_emitted(player, "caches_cleared")
	assert_eq(wolf._ease._pose_owed, 0.0)


func test_carriage_cached_path_matches_static_point_along() -> void:
	var carriage: Carriage = Carriage.new()

	carriage.route = IRREGULAR_ROUTE
	add_child_autofree(carriage)

	for distance: float in [-41.3, 0.0, 5.5, 17.0, 22.8, 45.2, 123.7]:
		var cached: Vector3 = carriage._point_along_cached(distance)
		var exact: Vector3 = Carriage.point_along(IRREGULAR_ROUTE, distance)

		assert_almost_eq(cached.distance_to(exact), 0.0, 0.001, "at %.1f m" % distance)


## A villager's body, animated by hand like those of the square and the road.
func _villager_model() -> CharacterModel:
	var model: CharacterModel = MODEL_SCENE.instantiate()

	model.body_scene = BODY_SCENE
	model.uses_distance_detail = true
	add_child_autofree(model)
	model.set_process(false)

	return model


func _one_shot_of(player: AnimationPlayer) -> StringName:
	for clip in player.get_animation_list():
		if player.get_animation(clip).loop_mode == Animation.LOOP_NONE:
			return clip

	return &""


func _pose_of(skeleton: Skeleton3D) -> Array[Transform3D]:
	var pose: Array[Transform3D] = []

	for bone in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_pose(bone))

	return pose
