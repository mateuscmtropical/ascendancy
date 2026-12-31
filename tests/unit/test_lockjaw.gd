extends GutTest
## O Lockjaw: fechado é um baú; quem abre leva a mordida, quem bate primeiro o pega dormindo; de
## tampa fechada o golpe quase não entra; largado, vira baú de novo; e os dois das masmorras ficam
## no chão delas, longe do baú de verdade o bastante para se escolher.

const STEP: float = 1.0 / 60.0
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hero: PlayerController
var _jaw: Creature
var _mind: LockjawTactics


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.global_position = Vector3(0.0, 0.0, 1.4)
	_jaw = Creature.new()
	_jaw.species = Creature.Species.LOCKJAW
	_jaw.tactics = ArmorTactics.of_role(LockjawTactics.ROLE)
	_jaw.is_varied = false
	_jaw.prey = _hero
	add_child_autofree(_jaw)
	_mind = _jaw.tactics as LockjawTactics


func test_asleep_it_is_a_chest_like_any_other() -> void:
	assert_true(_mind.is_asleep)
	assert_false(_jaw.is_physics_processing(), "it does not see who comes")
	assert_false(_jaw._body.is_in_group(TargetLock.GROUP))
	assert_false(_jaw._body._crystal.visible)
	assert_eq(
		_mind._switch._prompt.text,
		InputHints.prompt(&"interact", DungeonChest.PROMPT),
		"same words"
	)


func test_who_opens_it_is_bitten_unless_he_steps_out() -> void:
	var life: Vitals = (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals

	_mind._switch.use()
	assert_false(_mind.is_asleep)
	assert_eq(_jaw._artist.current(), &"gulp")
	_run(20)
	assert_eq(life.share(Vitals.Pool.HEALTH), 1.0, "time to get away")
	_run(25)
	assert_lt(life.share(Vitals.Pool.HEALTH), 1.0)
	assert_false(life.is_dead())


func test_who_strikes_first_catches_it_asleep() -> void:
	var full: float = CreatureStats.HEALTH_BY_SPECIES[Creature.Species.LOCKJAW]
	var asleep: float
	var awake: float

	_strike()
	asleep = full - _jaw.vitals.value(Vitals.Pool.HEALTH)
	assert_false(_mind.is_asleep)
	assert_false(_jaw.vitals.is_dead())
	assert_true(_jaw.is_stunned())
	assert_true(_jaw._body.is_in_group(TargetLock.GROUP))
	awake = _jaw.vitals.value(Vitals.Pool.HEALTH)
	_strike()
	awake -= _jaw.vitals.value(Vitals.Pool.HEALTH)
	assert_gt(asleep, awake * 1.5)


func test_a_shut_lid_turns_the_blade() -> void:
	_mind._switch.use()
	_jaw._artist._begin(&"clam")
	assert_almost_eq(_mind.wound_scale(), LockjawTactics.SHUT_WOUND, 0.001)
	_jaw._artist._clock = JawArts.LOCKJAW["moves"][&"clam"]["shut"] + 0.01
	assert_almost_eq(_mind.wound_scale(), 1.0, 0.001)


func test_left_alone_it_goes_back_and_shuts() -> void:
	_strike()
	_jaw._stun = 0.0
	_jaw.global_position = Vector3(4.0, 0.0, 3.0)
	_jaw._mood = Creature.Mood.GO_HOME

	# Dormindo ele não processa mais no jogo; tocado à mão, caçaria o herói de dentro do baú.
	for _tick in 240:
		if not _mind.is_asleep:
			_run(1)

	assert_true(_mind.is_asleep)
	assert_eq(_jaw.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_almost_eq(_jaw.global_position.distance_to(_jaw.home), 0.0, 0.05)
	assert_false(_jaw._body._crystal.visible)


func test_it_strings_its_three_weapons_together() -> void:
	var seen: Dictionary[StringName, bool] = {}
	var life: Vitals = (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals

	_jaw.seed_random(5)
	_mind._switch.use()

	for tick in 60 * 45:
		life.refill()
		CombatStep.tick(_jaw, STEP)

		if tick % 240 == 0:
			_hero.global_position = _jaw.global_position + Vector3(0.0, 0.0, 1.2 + tick % 3 * 1.4)

		seen[_jaw._artist.current()] = true

	assert_gte(seen.size(), 7, "%s" % seen)


func test_the_two_of_the_dungeons_stand_on_their_floors() -> void:
	for plan: GDScript in [
		preload("res://world/dungeons/tower_plan.gd"),
		preload("res://world/dungeons/citadel_plan.gd")
	]:
		var constants: Dictionary = plan.get_script_constant_map()
		var posts: Array = (constants["GUARDS"] as Array).filter(
			func(post: Dictionary) -> bool: return post["species"] == Creature.Species.LOCKJAW
		)
		var spot: Vector2 = posts[0]["spots"][0]
		var real: Vector3 = constants["CHEST_SPOT"]

		assert_eq(posts.size(), 1)
		assert_almost_eq(constants["FLOOR"].height_at(spot.x, spot.y), posts[0]["floor"], 0.6)
		assert_gt(spot.distance_to(Vector2(real.x, real.z)), 3.0)

		for turn in 8:
			var edge: Vector2 = spot + Vector2.from_angle(turn * TAU / 8) * 1.1
			var name: String = "%s %s" % [plan.resource_path, edge]

			assert_almost_eq(
				constants["FLOOR"].height_at(edge.x, edge.y), posts[0]["floor"], 0.7, name
			)

		for piece: Array in plan.pieces():
			var at: Vector3 = piece[1]

			if absf(at.y - posts[0]["floor"]) < 2.0:
				assert_gt(Vector2(at.x, at.z).distance_to(spot), 1.7, "%s" % [piece])


func _strike() -> void:
	var chest: Vector3 = _jaw.global_position + Vector3.UP * 0.4
	var blow: Impact = Impact.new(chest + Vector3.BACK, Vector3.FORWARD, 0.8, 40.0, 2.0)

	_jaw.take_world_impact(blow, _hero)


func _run(ticks: int) -> void:
	for _index in ticks:
		CombatStep.tick(_jaw, STEP)


func test_each_snap_closes_and_the_final_hold_outlasts_the_other_two() -> void:
	var artist := _jaw._artist
	artist._begin(&"triple_snap")
	for i in 3:
		artist._done = i
		artist._clock = artist._strikes()[i].x
		assert_eq(JawArts.bite(artist, 1, INF, i, 0.2, 1), 0.0)
		artist._done += 1
		artist._clock += 0.09
		assert_eq(JawArts.bite(artist, 1, 0.09, i, 0.2, 1) == 0.0, i == 2)
