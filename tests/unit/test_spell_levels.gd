extends GutTest
## The charge levels of the starter spells (owner, 27/12): a new hero has only the first one, more
## Intelligence opens the next, and each does something the one before did not. And what a spell
## that lands gives back to the bodies and to the camera.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const MANA: Vitals.Pool = Vitals.Pool.MANA
const STEP: float = 1.0 / 60.0

var _player: PlayerController
var _cast: QuickCast
var _vitals: Vitals
var _darts: QuickSpell
var _gust: QuickSpell
var _frost: QuickSpell


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_cast = _player.get_node("QuickCast")
	_vitals = _player.get_node("Vitals")
	_darts = _player.get_node("StarDartSpell")
	_gust = _player.get_node("GustSpell")
	_frost = _player.get_node("FrostSpell")
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release(QuickCast.ACTION)


func test_every_level_asks_more_and_gives_more() -> void:
	for spell in _cast.spells:
		var numbers: QuickSpellNumbers = spell.numbers

		assert_eq(numbers.level_count(), 4, numbers.title)
		assert_eq(numbers.charge_seconds, 0.0, "a tap casts")

		for level in range(2, numbers.level_count() + 1):
			var here: QuickSpellNumbers = numbers.at(level)
			var before: QuickSpellNumbers = numbers.at(level - 1)

			assert_gt(here.intelligence, before.intelligence)
			assert_gt(here.charge_seconds, before.charge_seconds)
			assert_gt(here.mana, before.mana)
			assert_gt(here.energy * here.count, before.energy * before.count - 0.01)


func test_a_new_hero_holds_only_the_first_level() -> void:
	await _hold(_darts, 2.5)

	assert_true(_cast.is_charging(), "it waits in the hand")
	assert_eq(_darts.level_now(), 1)

	await _let_go()

	assert_eq(_darts.level, 1)
	assert_almost_eq(_vitals.value(MANA), 100.0 - _darts.numbers.mana, 1.5)


func test_intelligence_opens_the_levels_one_by_one() -> void:
	for level in range(1, _frost.level_count() + 1):
		_learn(_frost.numbers.at(level).intelligence)
		await _hold(_frost, 2.0)

		assert_eq(_frost.level_now(), level)

		await _let_go()

		assert_eq(_frost.level, level)
		await wait_physics_frames(80)


func test_a_level_is_reached_at_its_time_and_told_once() -> void:
	_learn(40)
	watch_signals(_cast)
	await _hold(_gust, _gust.numbers.at(3).charge_seconds + 0.1)

	assert_signal_emit_count(_cast, "level_reached", 2, "II and III")
	assert_true(_cast._signs.is_on())
	assert_eq(_cast._signs._level, 3)

	await _let_go()

	assert_false(_cast._signs.is_on(), "nothing stays on the hero")


func test_the_charge_stops_at_what_the_mana_pays() -> void:
	_learn(40)
	_vitals.spend(MANA, _vitals.value(MANA) - _frost.numbers.at(2).mana - 0.5)
	await _hold(_frost, 2.0)

	assert_eq(_frost.level_now(), 2)


func test_the_right_button_and_a_roll_give_it_up_for_free() -> void:
	var cancel: InputEventAction = InputEventAction.new()

	watch_signals(_cast)
	_learn(40)
	cancel.action = QuickCast.CANCEL_ACTION
	cancel.pressed = true
	await _hold(_darts, 1.0)
	_cast._input(cancel)

	assert_false(_cast.is_casting())
	Input.action_release(QuickCast.ACTION)
	await wait_physics_frames(30)
	await _hold(_darts, 1.0)
	(_player.get_node("PlayerDodge") as PlayerDodge).start(Vector3.RIGHT)

	assert_false(_cast.is_casting())
	assert_signal_not_emitted(_cast, "cast_struck")
	assert_eq(_vitals.value(MANA), _vitals.maximum(MANA))


func test_a_hit_takes_a_held_charge_but_not_one_already_let_go() -> void:
	var stagger: PlayerStagger = _player.get_node("PlayerStagger")

	watch_signals(_cast)
	_learn(40)
	await _hold(_darts, 1.0)
	stagger.staggered.emit(false)

	assert_false(_cast.is_casting())
	assert_signal_not_emitted(_cast, "cast_struck")

	Input.action_release(QuickCast.ACTION)
	await wait_physics_frames(30)
	await _hold(_darts, 1.0)
	Input.action_release(QuickCast.ACTION)
	await wait_physics_frames(2)
	stagger.staggered.emit(false)

	assert_signal_emit_count(_cast, "cast_struck", 1)


func test_he_walks_while_he_holds_it() -> void:
	_learn(40)
	Input.action_press(&"move_forward")
	await _hold(_darts, 0.8)

	assert_gt(Vector2(_player.velocity.x, _player.velocity.z).length(), 1.0)
	Input.action_release(&"move_forward")


func test_the_dart_of_the_third_level_leaps_to_a_second_enemy() -> void:
	var near: Creature = _spawn(Creature.Species.BOAR, _at(6.0))
	var far: Creature = _spawn(Creature.Species.BOAR, _at(9.0, 3.5))

	_strike(_darts, 3, near)
	await wait_physics_frames(80)

	assert_lt(near.vitals.value(HEALTH), near.vitals.maximum(HEALTH))
	assert_lt(far.vitals.value(HEALTH), far.vitals.maximum(HEALTH), "nobody aimed at him")


func test_the_comet_bursts_over_the_whole_group() -> void:
	var middle: Creature = _spawn(Creature.Species.SLIME_BRUTE, _at(7.0))
	var beside: Creature = _spawn(Creature.Species.SLIME_BRUTE, _at(7.0, 1.8))
	var full: float = beside.vitals.value(HEALTH)

	_darts.level = 4
	_darts.aim_body = middle
	StarDart.new_comet(_darts, middle.global_position, middle).loose(
		_at(1.0) + Vector3.UP, _darts.front()
	)
	await wait_physics_frames(40)

	assert_lt(beside.vitals.value(HEALTH), full)


func test_the_gust_of_the_third_level_goes_all_round() -> void:
	var behind: Creature = _spawn(Creature.Species.BOAR, _at(-2.0))

	_strike(_gust, 3, null)

	assert_gt(_flat_distance(behind), 3.0)
	assert_true(behind.is_stunned())


func test_the_whirlwind_draws_them_in_and_throws_them_out() -> void:
	var boar: Creature = _spawn(Creature.Species.SLIME_BRUTE, _at(6.0, 3.0))
	var whirl: GustWhirl
	var before: float

	_gust.level = 4
	whirl = GustWhirl.send(_gust, _at(4.0), _gust.front(), _gust.power)
	before = boar.global_position.distance_to(whirl.global_position)
	await wait_physics_frames(24)

	assert_lt(boar.global_position.distance_to(whirl.global_position), before - 0.5)

	await wait_physics_frames(roundi(GustWhirl.SECONDS * 60.0))

	assert_false(is_instance_valid(whirl), "it ends")
	assert_lt(boar.vitals.value(HEALTH), boar.vitals.maximum(HEALTH))


func test_the_frost_of_the_third_level_opens_in_three_lines() -> void:
	var aside: Creature = _spawn(
		Creature.Species.BOAR,
		_at(8.0, 8.0 * tan(deg_to_rad(_frost.numbers.at(3).spread_degrees / 2.0)))
	)

	_strike(_frost, 1, null)
	await wait_physics_frames(40)

	assert_eq(aside.vitals.value(HEALTH), aside.vitals.maximum(HEALTH), "one line passes by him")

	_strike(_frost, 3, null)
	await wait_physics_frames(40)

	assert_lt(aside.vitals.value(HEALTH), aside.vitals.maximum(HEALTH))


func test_the_crown_of_the_last_level_freezes_solid() -> void:
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, _at(6.0))

	brute.vitals.set_base_maximum(HEALTH, 2000.0)
	brute.vitals.refill()
	_strike(_frost, 4, brute)
	await wait_physics_frames(40)

	assert_almost_eq(brute.life_pace, FrostSpell.FROZEN_PACE, 0.02)


func test_a_landed_gust_stops_both_bodies_and_throws_the_view() -> void:
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, _seen_at(2.2))
	var camera: PlayerCamera = (_player.get_node("SpellCaster") as SpellCaster).camera
	var is_brute_held: bool = false
	var is_hero_held: bool = false
	var is_view_thrown: bool = false

	_cast.pick(_gust)
	_cast.ask()

	# The hold of the hero is a few hundredths of a second: looked for on every step.
	for step in 40:
		await get_tree().physics_frame
		is_brute_held = is_brute_held or HitFreeze.is_held(brute)
		is_hero_held = is_hero_held or HitFreeze.is_held(_player)
		is_view_thrown = is_view_thrown or camera.impulse.is_running()

	assert_true(is_brute_held)
	assert_true(is_hero_held, "he hits it with his hand")
	assert_true(is_view_thrown)


func test_a_dart_that_lands_far_does_not_stop_the_hero() -> void:
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, _seen_at(9.0))
	var has_held: bool = false

	_darts.aim_body = brute
	_cast.pick(_darts)
	_cast.ask()

	for frame in 45:
		await wait_physics_frames(1)
		has_held = has_held or HitFreeze.is_held(brute)
		assert_false(HitFreeze.is_held(_player))

	assert_true(has_held)


func test_with_nobody_locked_he_turns_to_the_one_in_front() -> void:
	var ahead: Vector3 = _cast._look_way()
	var boar: Creature = _spawn(
		Creature.Species.BOAR, _player.global_position + ahead.rotated(Vector3.UP, 0.4) * 4.0
	)

	_cast.pick(_darts)
	_cast.ask()
	await wait_physics_frames(6)

	assert_eq(_darts.aim_body, boar._body)


func test_only_the_last_levels_of_the_fireball_throw_cinders() -> void:
	var levels: FireballLevels = FireballLevels.table()
	var counts: Array[int] = []

	for level in range(1, levels.count() + 1):
		var ball: Fireball = (
			(load("res://features/combat/fireball.tscn") as PackedScene).instantiate()
		)
		var cinders: FireballCinders

		add_child_autofree(ball)
		ball.energy = FireballSpell.energy_for(levels.top_of(level), levels.top_of(level))
		cinders = FireballCinders.scatter(ball, _at(10.0), Fireball.seen_radius_for(ball.energy))
		counts.append(cinders.count() if cinders != null else 0)

		if cinders != null:
			cinders.queue_free()

	assert_eq(counts.slice(0, 3), [0, 0, 0] as Array[int])
	assert_gt(counts[3], 0)
	assert_gt(counts[4], counts[3])


func _strike(spell: QuickSpell, level: int, target: Node3D) -> void:
	spell.level = level
	spell.aim_at(_at(12.0))
	spell.aim_body = target
	spell.strike()


func _hold(spell: QuickSpell, seconds: float) -> void:
	_cast.pick(spell)
	Input.action_press(QuickCast.ACTION)
	_cast.ask(QuickCast.ACTION)
	await wait_physics_frames(roundi(seconds / STEP))


func _let_go() -> void:
	Input.action_release(QuickCast.ACTION)
	await wait_physics_frames(roundi(_cast.picked.numbers.heavy_strike_seconds / STEP) + 3)


func _learn(points: int) -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, points, _vitals)
	_vitals.refill()


func _at(ahead: float, aside: float = 0.0) -> Vector3:
	var front: Vector3 = _darts.front()

	return (
		_player.global_position * Vector3(1.0, 0.0, 1.0)
		+ front * ahead
		+ front.cross(Vector3.UP) * aside
	)


## metres ahead of where the camera looks.
func _seen_at(metres: float) -> Vector3:
	return _player.global_position * Vector3(1.0, 0.0, 1.0) + _cast._look_way() * metres


func _flat_distance(creature: Creature) -> float:
	return ((creature.global_position - _player.global_position) * Vector3(1.0, 0.0, 1.0)).length()


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _player
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature
