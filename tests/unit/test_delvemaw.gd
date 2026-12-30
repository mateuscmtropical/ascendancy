extends GutTest
## A Delvemaw: espera e corre debaixo da terra, estoura onde o herói estava com o anel antes, sai
## para brigar, fica presa depois de despencar, e o golpe no monte dói menos.

const STEP: float = 1.0 / 60.0
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hero: PlayerController


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)


func test_it_waits_under_the_ground_with_only_the_mound_showing() -> void:
	var worm: Creature = _spawn(Vector3(0.0, 0.0, 20.0), 1)
	var model: DelvemawModel = _model(worm)

	_run(worm, 1.0)
	assert_true(model.is_buried())
	assert_true(model._mound.visible)
	assert_false(model._rim.visible)
	assert_eq(worm.tactics.wound_scale(), DelveTactics.BURIED_WOUND)


func test_it_bursts_out_where_the_hero_was_with_the_ring_first() -> void:
	var worm: Creature = _spawn(Vector3(0.0, 0.0, 7.0), 2)
	var model: DelvemawModel = _model(worm)
	var ring: WarnRing

	worm.alert()
	_run(worm, 0.3)
	worm.global_position = Vector3(0.0, 0.0, 7.0)
	_life().refill()
	worm._artist._begin(&"erupt")

	while worm._artist.seconds_to_strike() > 0.05:
		_tick(worm)

	assert_true(model.is_buried(), "still under when the ring closes")
	assert_lt(worm._flat(worm.global_position - _hero.global_position).length(), 1.0)

	for one in get_children():
		if one is WarnRing and not one.is_queued_for_deletion():
			ring = one

	assert_not_null(ring)
	assert_almost_eq(ring.global_position.distance_to(worm.global_position), 0.0, 0.3)
	_run(worm, 0.35)
	assert_false(model.is_buried())
	assert_lt(_life().share(Vitals.Pool.HEALTH), 1.0)


func test_it_stands_up_to_fight_and_strings_its_blows() -> void:
	var worm: Creature = _spawn(Vector3(0.0, 0.0, 6.0), 3)
	var seen: Dictionary[StringName, bool] = {}
	var longest: int = 0
	var up: int = 0

	worm.alert()

	for _tick_index in 60 * 50:
		_life().refill()
		_tick(worm)
		seen[worm._artist.current()] = true
		longest = maxi(longest, worm._artist.chain())
		up += 0 if _model(worm).is_buried() else 1

	assert_gte(seen.size(), 7, "%s" % seen)
	assert_gte(longest, 3)
	assert_between(up / 3000.0, 0.3, 0.95)


func test_its_head_sticks_after_the_fall_and_the_blow_hurts_more() -> void:
	var worm: Creature = _spawn(Vector3(0.0, 0.0, 2.0), 4)
	var model: DelvemawModel = _model(worm)

	worm.alert()
	_run(worm, 0.4)
	worm._artist._begin(&"flail")

	while worm._artist.is_striking():
		_tick(worm)

	for _index in 12:
		_tick(worm)

	assert_true(model.is_stuck())
	assert_eq(worm.tactics.wound_scale(), DelveTactics.STUCK_WOUND)
	assert_gt(_head(model).z, 2.0, "the body lies ahead of the hole")
	assert_lt(model._body.position.y + _head(model).y, 0.9)


func test_a_blow_digs_it_out() -> void:
	var worm: Creature = _spawn(Vector3(0.0, 0.0, 1.5), 5)
	var model: DelvemawModel = _model(worm)

	_run(worm, 0.2)
	worm._stun = 0.6
	model.set_process(false)

	for _index in 20:
		model.pose(STEP)

	assert_false(model.is_buried())


func _head(model: DelvemawModel) -> Vector3:
	return model._bones.get_bone_global_pose(model._bones.find_bone("seg9")).origin


func _model(worm: Creature) -> DelvemawModel:
	return worm._body._model as DelvemawModel


func _run(worm: Creature, seconds: float) -> void:
	for _index in roundi(seconds / STEP):
		_tick(worm)


func _tick(worm: Creature) -> void:
	worm._physics_process(STEP)
	_model(worm).pose(STEP)


func _life() -> Vitals:
	return (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals


func _spawn(spot: Vector3, seed_value: int) -> Creature:
	var worm: Creature = Creature.new()

	worm.species = Creature.Species.DELVEMAW
	worm.tactics = ArmorTactics.of_role(DelveTactics.ROLE)
	worm.prey = _hero
	worm.position = spot
	worm.seed_random(seed_value)
	worm.group = [worm] as Array[Creature]
	add_child_autofree(worm)
	worm.set_physics_process(false)
	_model(worm).set_process(false)

	return worm
