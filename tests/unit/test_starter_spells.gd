extends GutTest
## What each starter spell does out there: the darts find the enemy, the gust opens room, the frost
## slows. A boss takes the damage and nothing else.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH

var _player: PlayerController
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
	_darts = _player.get_node("StarDartSpell")
	_gust = _player.get_node("GustSpell")
	_frost = _player.get_node("FrostSpell")
	await wait_physics_frames(3)


func test_the_darts_go_to_the_locked_enemy_even_off_the_aim() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, _at(9.0, 2.5))
	var full: float = boar.vitals.value(HEALTH)

	_darts.aim_at(_at(20.0) + Vector3.UP)
	_darts.aim_body = boar
	_darts.strike()

	assert_eq(_count(StarDart), _darts.numbers.count)

	await wait_physics_frames(50)

	assert_almost_eq(
		full - boar.vitals.value(HEALTH),
		_darts.numbers.energy * _darts.numbers.count,
		_darts.numbers.energy * 0.2,
		"every dart landed"
	)


func test_with_nobody_locked_they_find_the_one_near_the_aim() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, _at(10.0, 1.0))
	var full: float = boar.vitals.value(HEALTH)

	_darts.aim_at(_at(20.0) + Vector3.UP)
	_darts.strike()
	await wait_physics_frames(50)

	assert_lt(boar.vitals.value(HEALTH), full)


## Point blank the outer darts went round a body that stood closer than their turn.
func test_the_darts_all_land_on_a_body_right_in_front() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, _at(1.6))
	var full: float = boar.vitals.value(HEALTH)

	_darts.aim_body = boar
	_darts.strike()
	await wait_physics_frames(30)

	assert_almost_eq(
		full - boar.vitals.value(HEALTH), _darts.numbers.energy * _darts.numbers.count, 12.0
	)


func test_the_darts_clean_up_after_themselves() -> void:
	_darts.strike()
	await wait_physics_frames(120)

	assert_eq(_count(StarDart), 0)


func test_the_gust_shoves_who_is_in_front_and_not_who_is_behind() -> void:
	var ahead: Creature = _spawn(Creature.Species.BOAR, _at(2.0))
	var behind: Creature = _spawn(Creature.Species.BOAR, _at(-2.0))
	var full: float = ahead.vitals.value(HEALTH)

	_gust.strike()

	assert_gt(_flat_distance(ahead), 2.0 + _gust.numbers.shove * 0.5, "room to breathe")
	assert_lt(ahead.vitals.value(HEALTH), full)
	assert_true(ahead.is_stunned(), "his blow is broken")
	assert_almost_eq(_flat_distance(behind), 2.0, 0.2)
	assert_eq(behind.vitals.value(HEALTH), full)


func test_the_gust_does_not_push_through_a_wall() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, _at(2.0))

	_wall(_at(3.6))
	await wait_physics_frames(2)
	_gust.strike()

	assert_lt(_flat_distance(boar), 3.6)


func test_the_frost_hurts_once_and_slows_then_thaws() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, _at(4.0))
	var full: float = boar.vitals.value(HEALTH)

	_frost.aim_at(_at(9.0))
	_frost.strike()
	await wait_physics_frames(30)

	assert_almost_eq(
		full - boar.vitals.value(HEALTH),
		_frost.numbers.energy,
		_frost.numbers.energy * 0.25,
		"once, however many spikes touch it"
	)
	assert_not_null(Chill.of(boar))
	assert_almost_eq(boar.life_pace, _frost.numbers.chill_pace, 0.01)

	await wait_seconds(_frost.numbers.chill_seconds + 0.3)

	assert_null(Chill.of(boar), "thawed")
	assert_eq(boar.life_pace, 1.0)
	assert_null(_skin_on(boar), "and no frost left on the skin")


func test_a_chilled_creature_walks_slower() -> void:
	var free: Creature = _spawn(Creature.Species.SLIME, _at(9.0, -6.0))
	var cold: Creature = _spawn(Creature.Species.SLIME, _at(9.0, 6.0))
	var starts: Array[Vector3] = [free.global_position, cold.global_position]

	Chill.take(cold, 0.4, 10.0)
	free.alert()
	cold.alert()
	await wait_physics_frames(60)

	assert_lt(
		cold.global_position.distance_to(starts[1]),
		free.global_position.distance_to(starts[0]) * 0.75
	)


func test_a_wall_ends_the_line_of_spikes() -> void:
	var before: int = _count(FrostSpike)

	_wall(_at(5.0))
	await wait_physics_frames(2)
	_frost.aim_at(_at(9.0))
	_frost.strike()

	assert_between(_count(FrostSpike) - before, 1, _frost.numbers.count - 1)


func test_a_boss_is_hurt_but_neither_shoved_nor_slowed() -> void:
	var boss: Boss = Boss.new(&"mini_north")

	boss.prey = _player
	add_child_autofree(boss)
	boss.set_physics_process(false)
	boss.global_position = _at(2.5)

	SpellTouch.shove(boss, Vector3.RIGHT, 3.0)
	SpellTouch.chill(boss, 0.5, 2.0)

	assert_almost_eq(boss.global_position.distance_to(_at(2.5)), 0.0, 0.001)
	assert_null(Chill.of(boss))
	assert_eq(boss.life_pace, 1.0)


## The buckler held every blow up to 100, and the starter spells hit softer than that.
func test_a_buckler_does_not_hold_them() -> void:
	var bandit: Creature = _spawn(Creature.Species.BANDIT, _at(3.0))
	var spell: Impact = Impact.new(
		bandit.global_position, -bandit.global_basis.z, 0.5, _darts.numbers.energy
	)

	assert_true(CreatureBlows.is_guarded(bandit, spell), "a cut this soft it holds")

	spell.is_spell = true

	assert_false(CreatureBlows.is_guarded(bandit, spell))


func test_the_kill_is_the_players() -> void:
	var dart: StarDart = StarDart.new_from(_darts, _at(5.0), null)

	dart.loose(_at(1.0), Vector3.FORWARD)

	assert_eq(BlowAuthor.of(dart), _player)
	assert_eq(BlowAuthor.of(_gust), _player)

	dart.free()


## Intelligence makes the starter spells hurt more, as it does the great ones.
func test_intelligence_counts_for_them() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, _at(2.5))
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var full: float = boar.vitals.value(HEALTH)

	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 30, _player.get_node("Vitals"))
	_gust.strike()

	assert_gt(full - boar.vitals.value(HEALTH), _gust.numbers.energy * 1.1)


## metres ahead of the body, and aside.
func _at(ahead: float, aside: float = 0.0) -> Vector3:
	var front: Vector3 = _darts.front()

	return (
		_player.global_position * Vector3(1.0, 0.0, 1.0)
		+ front * ahead
		+ front.cross(Vector3.UP) * aside
	)


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _player
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _wall(spot: Vector3) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(8.0, 6.0, 0.4)
	shape.shape = box
	wall.collision_layer = Destruction.WORLD_LAYER
	wall.add_child(shape)
	add_child_autofree(wall)
	wall.global_position = spot
	wall.look_at(_player.global_position * Vector3(1.0, 0.0, 1.0))


func _flat_distance(creature: Creature) -> float:
	var out: Vector3 = creature.global_position - _player.global_position

	return Vector2(out.x, out.z).length()


func _skin_on(creature: Creature) -> Material:
	return creature._body._meshes[0].material_overlay


func _count(kind: Script) -> int:
	return get_tree().root.get_children().filter(is_instance_of.bind(kind)).size()
