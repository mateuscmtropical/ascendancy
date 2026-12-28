extends GutTest
## Volt Snap: lightning that is already there. It stops at the first thing in the line, leaps on to
## others by level, comes down from above on the last ones and leaves nothing behind when given up.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const NUMBERS: QuickSpellNumbers = preload("res://features/magic/volt_snap.tres")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH

var _player: PlayerController
var _spell: VoltSnapSpell
var _cast: QuickCast


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(floor_body)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_spell = _player.get_node("VoltSnapSpell")
	_cast = _player.get_node("QuickCast")
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release(QuickCast.ACTION)

	for node: Node in get_tree().root.get_children():
		if node is VoltArc or node is VoltStorm:
			node.queue_free()

	await wait_physics_frames(2)


func test_a_locked_enemy_cannot_be_hit_through_another() -> void:
	var first: Creature = _spawn(4.0)
	var last: Creature = _spawn(8.0)

	_strike(1, last)

	assert_true(_is_hurt(first))
	assert_false(_is_hurt(last))


func test_a_wall_stops_it() -> void:
	var target: Creature = _spawn(8.0)
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(3, 5, 3)
	shape.shape = box
	wall.collision_layer = Destruction.WORLD_LAYER
	wall.add_child(shape)
	wall.position = _player.global_position + _spell.front() * 4.0
	add_child_autofree(wall)
	await wait_physics_frames(2)
	_strike(1, target)

	assert_false(_is_hurt(target))


func test_a_miss_ends_at_its_reach() -> void:
	var target: Creature = _spawn(NUMBERS.reach + 4.0)

	_strike(1, target)

	var arcs: Array[Node] = _arcs()

	assert_false(_is_hurt(target))
	assert_eq(arcs.size(), 1)
	assert_almost_eq((arcs[0] as VoltArc)._span.length(), NUMBERS.reach, 0.001)
	assert_false((arcs[0] as VoltArc)._contact)


## I: one body. II, III and IV: as many more as the level says, each hurt once by a leap.
func test_every_level_leaps_on_to_one_more() -> void:
	for level in range(1, _spell.level_count() + 1):
		var first: Creature = _spawn(5.0)
		var others: Array[Creature] = []

		for index in 4:
			others.append(_spawn(5.0 + 1.2 * (index % 2), 3.9 * (1.0 if index < 2 else -1.0)))

		_strike(level, first)

		assert_true(_is_hurt(first))
		assert_eq(others.filter(_is_hurt).size(), NUMBERS.at(level).repeats, "level %d" % level)
		await wait_physics_frames(80)

		for creature: Creature in others + [first]:
			creature.free()


func test_the_thunderbolt_of_the_last_level_hurts_everybody_round_it() -> void:
	var first: Creature = _spawn(6.0)
	var beside: Creature = _spawn(6.0, 2.0)
	var alone: Creature = _spawn(6.0, 9.0)
	var full: float = first.vitals.value(HEALTH)

	_strike(4, first)

	assert_true(_is_hurt(beside))
	assert_false(_is_hurt(alone))
	assert_gt(full - first.vitals.value(HEALTH), NUMBERS.at(4).energy * 0.5)
	assert_eq(get_tree().root.get_children().filter(is_instance_of.bind(VoltStorm)).size(), 1)


## Nothing of it stays in the tree after its last crackle.
func test_the_storm_goes_away_by_itself() -> void:
	_strike(4, _spawn(6.0))
	await wait_seconds(VoltStorm.CRACKLE_SECONDS + VoltField.WAVE_SECONDS + 0.6)

	assert_eq(_arcs().size(), 0)
	assert_eq(get_tree().root.get_children().filter(is_instance_of.bind(VoltStorm)).size(), 0)


func test_the_contact_stops_both_bodies_and_nobody_else() -> void:
	var target: Creature = _spawn(3.0)
	var idle: Creature = _spawn(9.0)
	var look: Vector3 = _cast._look_way()
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var start: Vector3 = target.position
	var clock: float = Engine.time_scale

	var held: Array[bool] = []

	# In front of the camera, not of the model: the cast turns him that way.
	target.global_position = _player.global_position + look * 3.0
	idle.global_position = _player.global_position - look * 6.0
	start = target.position
	_cast.pick(_spell)
	_cast.cast_struck.connect(
		func(_cast_spell: QuickSpell) -> void:
			for body: Node3D in [target, _player, idle]:
				held.append(HitFreeze.is_held(body))
	)
	_cast.ask()
	await wait_until(func() -> bool: return _is_hurt(target), 1.0)

	assert_eq(held, [true, true, false] as Array[bool], "the enemy and the hero, not the other")
	assert_eq(Engine.time_scale, clock)
	assert_true(camera.impulse.is_running())
	assert_true(target._body._is_flash_shown)
	assert_gte((target.position - start).dot(look), 0.0)


## With nobody locked it finds the one near the aim, not the one off to the side.
func test_it_finds_the_enemy_in_front_by_itself() -> void:
	var beside: Creature = _spawn(5.0, 1.6)
	var away: Creature = _spawn(1.0, 4.0)

	_spell.aim_at(_player.global_position + _spell.front() * 12.0 + Vector3.UP)
	_strike(1, null)

	assert_true(_is_hurt(beside))
	assert_false(_is_hurt(away))


func test_the_charge_runs_over_the_body_and_goes_when_given_up() -> void:
	var shade: ColorRect

	_learn(NUMBERS.at(4).intelligence)
	_hold()
	await wait_seconds(NUMBERS.at(4).charge_seconds + 0.3)

	assert_eq(_spell.level_now(), 4)
	assert_true(is_instance_valid(_spell._coil))
	shade = _spell._coil._field._shade
	assert_gt(shade.color.a, 0.0)
	assert_gt(shade.color.b, shade.color.r, "blue")

	_cast.give_up()
	await wait_physics_frames(3)

	assert_null(_spell._coil)
	assert_false(is_instance_valid(shade))


func test_he_steps_into_it_standing_and_not_walking() -> void:
	var start: Vector3 = _player.global_position

	_cast.pick(_spell)
	_cast.ask()
	await wait_physics_frames(14)

	var stepped: float = ((_player.global_position - start) * Vector3(1.0, 0.0, 1.0)).length()

	assert_almost_eq(stepped, NUMBERS.step_metres, 0.05)


func test_a_chain_of_three_ends_from_above() -> void:
	var target: Creature = _spawn(5.0)

	_spell.step = 2
	_strike(1, target)

	assert_eq(_arcs().size(), 2, "the arc and the bolt that comes down")
	assert_true(_spell.is_finisher())


func _strike(level: int, target: Node3D) -> void:
	_spell.level = level
	_spell.aim_body = target
	_spell.strike()


func _hold() -> void:
	_cast.pick(_spell)
	Input.action_press(QuickCast.ACTION)
	_cast.ask(QuickCast.ACTION)


func _learn(points: int) -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	combat.attributes.set_level(
		HeroAttributes.Stat.INTELLIGENCE, points, _player.get_node("Vitals")
	)


func _spawn(ahead: float, aside: float = 0.0) -> Creature:
	var creature: Creature = Creature.new()
	var side: Vector3 = _spell.front().cross(Vector3.UP)

	creature.species = Creature.Species.BOAR
	creature.prey = _player
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = _player.global_position + _spell.front() * ahead + side * aside
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _is_hurt(creature: Creature) -> bool:
	return creature.vitals.value(HEALTH) < creature.vitals.maximum(HEALTH) - 0.01


func _arcs() -> Array[Node]:
	return get_tree().root.get_children().filter(is_instance_of.bind(VoltArc))
