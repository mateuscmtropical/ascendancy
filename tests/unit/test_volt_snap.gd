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
	_spell = _player.get_node("VoltSnapSpell")
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in [QuickCast.ACTION, &"jump", &"dodge", SpellWheel.CAST_ACTION]:
		Input.action_release(action)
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

	assert_true(animations.has_animation_library(&"volt"))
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


func test_both_hands_have_a_complete_gesture(index: int = use_parameters([0, 1, 2])) -> void:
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


func test_impact_stops_only_two_bodies_and_throws_the_camera() -> void:
	var target: Creature = _spawn(4.0)
	var idle: Creature = _spawn(9.0)
	var start: Vector3 = target.position
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var rate: float = Engine.time_scale

	_spell.aim_body = target
	_spell.strike()
	assert_true(HitFreeze.is_held(target))
	assert_true(HitFreeze.is_held(_player))
	assert_false(HitFreeze.is_held(idle))
	assert_eq(Engine.time_scale, rate)
	assert_false(_player.pose_player().active)
	assert_true(camera.impulse.is_running())
	assert_true(target._body._is_flash_shown)
	assert_not_null(target._body._flinch_tween)
	assert_gt((target.position - start).dot(_spell.front()), 0.0)
	assert_almost_eq((_player.get_meta(HitFreeze.HOLD) as SceneTreeTimer).time_left, 0.035, 0.001)
	assert_almost_eq((target.get_meta(HitFreeze.HOLD) as SceneTreeTimer).time_left, 0.05, 0.001)


func test_levels_cap_by_intelligence_and_available_mana() -> void:
	var vitals: Vitals = _player.get_node("Vitals")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	assert_eq(_spell.top_level(), 1)
	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 12, vitals)
	assert_eq(_spell.top_level(), 1)
	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 13, vitals)
	assert_eq(_spell.top_level(), 2)
	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 17, vitals)
	assert_eq(_spell.top_level(), 3)
	vitals.spend(Vitals.Pool.MANA, vitals.value(Vitals.Pool.MANA) - 11.0)
	assert_eq(_spell.top_level(), 1)
	assert_eq(_spell.LEVELS.reached_after(0.29), 0)
	assert_eq(_spell.LEVELS.reached_after(0.32), 1)
	assert_eq(_spell.LEVELS.reached_after(0.68), 2)
	assert_eq(_spell.LEVELS.reached_after(1.1), 3)


func test_holding_casts_once_on_release(
	action: StringName = use_parameters([&"quick_cast", &"attack_punch"])
) -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	var vitals: Vitals = _player.get_node("Vitals")
	var mana: float = vitals.value(Vitals.Pool.MANA)

	watch_signals(_spell)
	Input.action_press(action)
	cast.pick(_spell)
	cast.ask(action)
	await wait_physics_frames(49)
	assert_signal_not_emitted(_spell, "released")
	assert_eq(_spell.level, 1)
	assert_true(is_instance_valid(_spell._charge))
	assert_false(_spell._charge.is_processing())
	assert_true(cast.wheel._crosshair.visible)
	assert_eq(cast.wheel._crosshair._level, 1)
	assert_eq(vitals.value(Vitals.Pool.MANA), mana)
	Input.action_release(action)
	await wait_physics_frames(12)
	assert_signal_emit_count(_spell, "released", 1)
	assert_almost_eq(vitals.value(Vitals.Pool.MANA), mana - _spell.cost(), 0.6)


func test_charged_forks_hit_different_targets(rank: int = use_parameters([1, 2, 3])) -> void:
	var first: Creature = _spawn(5.0)
	var left: Creature = _spawn(5.0)
	var right: Creature = _spawn(5.0)
	var side: Vector3 = _spell.front().cross(Vector3.UP) * 2.1
	left.position += side
	right.position -= side
	_spell.level = rank
	_spell.aim_body = first
	_spell.strike()
	assert_eq(_spell._struck.size(), rank)
	assert_true(_spell._struck.has(first))
	if rank == 3:
		assert_true(HitFreeze.is_held(left))
		assert_true(HitFreeze.is_held(right))
		assert_almost_eq((first.get_meta(HitFreeze.HOLD) as SceneTreeTimer).time_left, 0.14, 0.001)


func test_dash_or_jump_drops_charge_without_spending(
	action: StringName = use_parameters([&"dodge", &"jump"])
) -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	var vitals: Vitals = _player.get_node("Vitals")
	var mana: float = vitals.value(Vitals.Pool.MANA)
	cast.pick(_spell)
	Input.action_press(QuickCast.ACTION)
	cast.ask(QuickCast.ACTION)
	await wait_physics_frames(15)
	assert_true(_spell.gathering)
	assert_true(is_instance_valid(_spell._charge))
	Input.action_press(action)
	await wait_physics_frames(4)
	assert_false(cast.is_casting())
	assert_false(_spell.gathering)
	assert_eq(vitals.value(Vitals.Pool.MANA), mana)


func test_soft_aim_prefers_near_enemy_inside_cone() -> void:
	var near: Creature = _spawn(4.0)
	var far: Creature = _spawn(8.0)
	var outside: Creature = _spawn(1.0)
	var side: Vector3 = _spell.front().cross(Vector3.UP)
	near.position += side * 1.8
	outside.position -= side * 2.0
	assert_true(
		_spell.assisted_point(far.position).is_equal_approx(
			near.position + Vector3.UP * SpellTouch.AIM_HEIGHT
		)
	)


func test_cast_buffer_survives_hitstop_and_combo_has_a_finisher() -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	cast.pick(_spell)
	watch_signals(_spell)
	assert_almost_eq(cast.fighter.windows.buffer_seconds(), 0.12, 0.001)
	HitFreeze.hold(_player, _player.pose_player(), 35)
	cast.ask()
	assert_false(cast.is_casting())
	await wait_physics_frames(18)
	assert_signal_emit_count(_spell, "released", 1)
	cast.ask()
	await wait_physics_frames(18)
	assert_eq(_spell.sequence, 1)
	cast.ask()
	await wait_physics_frames(18)
	assert_eq(_spell.sequence, 2)
	assert_signal_emit_count(_spell, "released", 3)


func test_another_skill_takes_over_during_charge() -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	var gust: QuickSpell = _player.get_node("GustSpell")
	cast.pick(_spell)
	watch_signals(_spell)
	watch_signals(gust)
	Input.action_press(QuickCast.ACTION)
	cast.ask(QuickCast.ACTION)
	await wait_physics_frames(10)
	cast.pick(gust)
	cast.ask()
	Input.action_release(QuickCast.ACTION)
	await wait_physics_frames(14)
	assert_false(_spell.gathering)
	assert_signal_not_emitted(_spell, "released")
	assert_signal_emitted(gust, "released")


func test_higher_intelligence_increases_damage_on_the_same_tap() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var first: Creature = _spawn(4.0)
	var before: float = first.vitals.value(HEALTH)
	_spell.aim_body = first
	_spell.strike()
	var damage: float = before - first.vitals.value(HEALTH)
	first.position += Vector3.RIGHT * 20.0
	var second: Creature = _spawn(4.0)
	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 17, _player.get_node("Vitals"))
	_spell.aim_body = second
	_spell.strike()
	assert_gt(before - second.vitals.value(HEALTH), damage)


func test_wheel_explains_the_next_unlock() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var slot: int = wheel.spells.find(_spell)
	assert_eq(slot, 7)
	assert_eq(wheel.spell_notes()[slot], "Level I, II at 13")


func test_a_buffered_sword_comes_out_after_a_tap() -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	var hands: WeaponHands = _player.get_node("WeaponHands")
	hands.set_armed(true)
	cast.pick(_spell)
	cast.ask()
	await wait_physics_frames(5)
	cast.fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	await wait_physics_frames(7)
	assert_true(cast.fighter.is_attacking())
	assert_false(cast.is_casting())


func test_electric_palette_and_cancel_remove_charge_field() -> void:
	assert_gt(NUMBERS.color.b, NUMBERS.color.g)
	assert_gt(NUMBERS.color.g, NUMBERS.color.r)
	var coil: VoltArc = VoltArc.sample()
	add_child(coil)
	coil.set_process(false)
	coil.coil(Vector3.ZERO, Vector3.FORWARD, 3, 1.2)
	assert_gt(coil._light.light_color.g, coil._light.light_color.r)
	var shade: ColorRect = coil._field._shade
	assert_gt(shade.color.a, 0.0)
	coil.queue_free()
	await wait_physics_frames(2)
	assert_false(is_instance_valid(shade))
