extends GutTest
## Invariants for the GDScript CPU optimizations (zero behavior change, idle nodes sleep,
## cached paths and lookups stay exact).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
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


func test_carriage_cached_path_matches_static_point_along() -> void:
	var carriage: Carriage = Carriage.new()

	carriage.route = IRREGULAR_ROUTE
	add_child_autofree(carriage)

	for distance: float in [-41.3, 0.0, 5.5, 17.0, 22.8, 45.2, 123.7]:
		var cached: Vector3 = carriage._point_along_cached(distance)
		var exact: Vector3 = Carriage.point_along(IRREGULAR_ROUTE, distance)

		assert_almost_eq(cached.distance_to(exact), 0.0, 0.001, "at %.1f m" % distance)
