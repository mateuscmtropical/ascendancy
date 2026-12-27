extends GutTest

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const NUMBERS: QuickSpellNumbers = preload("res://features/magic/volt_snap.tres")
const GESTURES: AnimationLibrary = preload("res://art/animations/volt_snap.glb")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH

var _player: PlayerController
var _spell: VoltSnapSpell


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(floor_body)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_spell = VoltSnapSpell.new()
	_spell.numbers = NUMBERS
	_spell.model = _player.get_node("CharacterModel")
	_spell.aim_from = _spell.model
	_player.add_child(_spell)
	await wait_physics_frames(3)


func after_each() -> void:
	await wait_physics_frames(35)


func test_a_locked_enemy_cannot_be_hit_through_another() -> void:
	var first: Creature = _spawn(4.0)
	var last: Creature = _spawn(8.0)
	var full: float = first.vitals.value(HEALTH)

	_spell.aim_body = last
	_spell.strike()
	assert_lt(first.vitals.value(HEALTH), full)
	assert_eq(last.vitals.value(HEALTH), full)
	assert_eq(_arcs(), 1)
	await wait_physics_frames(45)
	assert_eq(_arcs(), 0)


func test_a_wall_stops_the_discharge() -> void:
	var target: Creature = _spawn(8.0)
	var full: float = target.vitals.value(HEALTH)
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(3, 5, 3)
	shape.shape = box
	wall.collision_layer = Destruction.WORLD_LAYER
	wall.add_child(shape)
	add_child_autofree(wall)
	wall.global_position = _player.global_position + _spell.front() * 4.0
	await wait_physics_frames(2)
	_spell.aim_body = target
	_spell.strike()
	assert_eq(target.vitals.value(HEALTH), full)


func test_a_miss_ends_at_maximum_range() -> void:
	var target: Creature = _spawn(NUMBERS.reach + 4.0)
	var full: float = target.vitals.value(HEALTH)

	_spell.aim_body = target
	_spell.strike()
	assert_eq(target.vitals.value(HEALTH), full)
	assert_eq(_arcs(), 1)
	for child in get_tree().root.get_children():
		if child is VoltArc:
			assert_almost_eq(child._span.length(), NUMBERS.reach, 0.001)
			assert_false(child._contact)


func test_quick_cast_releases_two_separate_pulses() -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	var animations: AnimationPlayer = _spell.model.get_node("AnimationPlayer")
	var vitals: Vitals = _player.get_node("Vitals")
	var mana: float = vitals.value(Vitals.Pool.MANA)

	if not animations.has_animation_library(&"volt"):
		animations.add_animation_library(&"volt", GESTURES)
	watch_signals(_spell)
	cast.pick(_spell)
	cast.ask()
	assert_eq(vitals.value(Vitals.Pool.MANA), mana)
	await wait_physics_frames(10)
	assert_signal_emit_count(_spell, "released", 1)
	assert_almost_eq(vitals.value(Vitals.Pool.MANA), mana - NUMBERS.mana, 0.5)
	await wait_physics_frames(16)
	cast.ask()
	await wait_physics_frames(12)
	assert_signal_emit_count(_spell, "released", 2)


func test_both_hands_have_a_complete_gesture(index: int = use_parameters([0, 1])) -> void:
	for suffix: String in ["", "_Free"]:
		var clip: String = String(NUMBERS.clips[index]).get_slice("/", 1) + suffix
		var animation: Animation = GESTURES.get_animation(clip)
		assert_not_null(animation)
		assert_almost_eq(animation.length, NUMBERS.gesture_seconds, 0.001)
		assert_gt(animation.get_track_count(), 10)


func _spawn(distance: float) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.BOAR
	creature.prey = _player
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = _player.global_position + _spell.front() * distance
	creature.group = [creature]
	add_child_autofree(creature)
	return creature


func _arcs() -> int:
	return get_tree().root.get_children().filter(is_instance_of.bind(VoltArc)).size()
