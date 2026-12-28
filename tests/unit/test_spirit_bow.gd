extends GutTest
## Spirit Bow: it comes to the hand and stays; the sight is free while it is there, and each level
## of a drawn string does something the one before did not.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const NUMBERS: QuickSpellNumbers = preload("res://features/magic/spirit_bow.tres")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const MANA: Vitals.Pool = Vitals.Pool.MANA

var _player: PlayerController
var _bow: BowSpell
var _cast: QuickCast
var _wheel: SpellWheel
var _lock: TargetLock
var _vitals: Vitals


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(floor_body)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_player.make_camera_current()
	_bow = _player.get_node("BowSpell")
	_cast = _player.get_node("QuickCast")
	_wheel = _player.get_node("SpellWheel")
	_lock = _player.get_node("TargetLock")
	_vitals = _player.get_node("Vitals")
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release(&"attack_punch")

	for node: Node in get_tree().root.get_children():
		if node is MagicArrow or node is ArrowRain:
			node.queue_free()

	await wait_physics_frames(2)


func test_picked_it_comes_out_and_shoots_nothing() -> void:
	var mana: float = _vitals.value(MANA)

	_choose()
	await wait_physics_frames(20)

	assert_true(_bow.is_out)
	assert_eq(_arrows().size(), 0)
	assert_almost_eq(_vitals.value(MANA), mana, 0.01)
	assert_true(_wheel._crosshair.visible, "the point of the sight")


func test_the_lock_lets_go_and_does_not_catch() -> void:
	var target: Creature = _spawn(6.0)

	(_player.get_node("CameraYaw") as PlayerCamera).look_toward(target.global_position)
	await wait_physics_frames(2)
	_lock.toggle()
	assert_not_null(_lock.target())

	_bow.take_out()
	assert_null(_lock.target())

	_lock.toggle()
	assert_null(_lock.target())

	_bow.put_it_away()
	_lock.toggle()
	assert_not_null(_lock.target())


func test_the_right_click_puts_it_away_and_gives_the_weapons_back() -> void:
	var hands: WeaponHands = _player.get_node("WeaponHands")

	(_player.get_node("Inventory") as Inventory).add_item(&"espada_longa", 1)
	(_player.get_node("Inventory") as Inventory).equip(&"espada_longa")
	hands.set_armed(true)
	assert_true(hands.is_armed())

	_bow.take_out()
	assert_false(hands.is_armed())

	await wait_physics_frames(2)
	_press(&"attack_kick")
	await wait_physics_frames(3)

	assert_false(_bow.is_out)
	assert_true(hands.is_armed())
	assert_false(_wheel._crosshair.visible)


func test_a_click_is_an_arrow_and_not_a_punch() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	_bow.take_out()
	await wait_physics_frames(2)
	_press(&"attack_punch")
	await wait_physics_frames(2)
	_release(&"attack_punch")
	await wait_physics_frames(16)

	assert_eq(_arrows().size(), 1)
	assert_false(fighter.is_attacking())
	assert_almost_eq(_vitals.value(MANA), 100.0 - NUMBERS.mana, 1.5)


## The enemy stands beside the line of the sight: nothing turns to him, no arrow curves.
func test_it_goes_where_the_sight_looks_and_to_nobody() -> void:
	var beside: Creature = _spawn(8.0, 1.8)

	_bow.take_out()
	_bow.level = 1
	_bow.aim_target = _player.global_position + _bow.front() * 20.0 + Vector3.UP
	_bow.strike()
	await wait_seconds(0.6)

	assert_false(_is_hurt(beside))


## The camera looks over the shoulder, and the arrow leaves the hand: both meet at who is under
## the point.
func test_the_point_finds_the_body_under_it() -> void:
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var target: Creature = _spawn(9.0)

	camera.look_toward(target.global_position + Vector3.UP * 0.5)
	_bow.take_out()
	await wait_physics_frames(30)
	camera.look_toward(target.global_position + Vector3.UP * 0.5)

	for tries in 12:
		var lens: Camera3D = camera.lens()
		var want: Vector3 = lens.global_position.direction_to(
			target.global_position + Vector3.UP * 0.5
		)

		camera.rotation.y += (-lens.global_basis.z).signed_angle_to(want, Vector3.UP)
		await wait_physics_frames(1)

	_bow.aim_at(camera.aim_point())

	assert_lt(_bow.aim_target.distance_to(target.global_position), 2.5)


func test_the_first_level_stops_at_the_first_body_and_the_second_goes_through() -> void:
	for level: int in [1, 2]:
		var line: Array[Creature] = [_goblin(5.0), _goblin(8.0), _goblin(11.0), _goblin(14.0)]

		await _shoot(level, line[3])

		assert_eq(line.filter(_is_hurt).size(), 1 + NUMBERS.at(level).repeats, "level %d" % level)

		for creature in line:
			creature.free()


func test_the_third_opens_a_fan() -> void:
	await _shoot(3, null, 1)

	assert_eq(_arrows().size(), NUMBERS.at(3).count)


func test_the_last_calls_the_rain_where_it_ends() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var beside: Creature = _spawn(13.5, 2.0)

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1.5, 6.0, 1.5)
	wall.collision_layer = Destruction.WORLD_LAYER
	wall.add_child(shape)
	wall.position = _player.global_position + _bow.front() * 15.0
	add_child_autofree(wall)
	await wait_physics_frames(2)
	await _shoot(4, null, 30)

	var rains: Array[Node] = get_tree().root.get_children().filter(is_instance_of.bind(ArrowRain))

	assert_eq(rains.size(), 1)
	await wait_seconds(_bow.rain_wait + _bow.rain_seconds + 1.4)
	assert_true(_is_hurt(beside))
	assert_eq(get_tree().root.get_children().filter(is_instance_of.bind(ArrowRain)).size(), 0)


func test_the_camera_comes_closer_and_goes_back() -> void:
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var usual: float = camera._spring_arm.spring_length
	var fov: float = camera.lens().fov

	_bow.take_out()
	await wait_seconds(1.0)
	assert_lt(camera._spring_arm.spring_length, usual - 0.8)

	_bow.put_it_away()
	await wait_seconds(1.6)
	assert_almost_eq(camera._spring_arm.spring_length, usual, 0.02)
	assert_almost_eq(camera.lens().fov, fov, 0.1)
	assert_false(_bow._pose.is_inside_tree(), "the arms are the body's again")


func test_another_spell_takes_the_hand() -> void:
	_bow.take_out()
	await wait_physics_frames(2)
	_cast.pick(_cast.spells[0])
	_cast.ask()

	assert_false(_bow.is_out)


## Drawn, the string is by the cheek and the bow ahead of the shoulder, up and down too.
func test_the_arms_follow_the_sight() -> void:
	var model: CharacterModel = _player._model

	_learn(NUMBERS.at(4).intelligence)
	_bow.take_out()
	_press(&"attack_punch")
	await wait_seconds(1.2)

	# The skeleton itself only has the clip here: what the modifiers did is in the anchors.
	var left: Vector3 = model.hand_point(&"hand_l")
	var right: Vector3 = model.hand_point(&"hand_r")
	var head: Vector3 = _bone(model.skeleton(), &"Head")

	assert_gt(left.distance_to(right), 0.45)
	assert_lt(right.distance_to(head), 0.45)
	assert_gt((left - _bone(model.skeleton(), &"upperarm_l")).normalized().dot(_bow._way), 0.9)


func _shoot(level: int, target: Node3D, frames: int = 40) -> void:
	var goal: Vector3 = _player.global_position + _bow.front() * 40.0 + Vector3.UP * 0.5

	_bow.take_out()
	await wait_physics_frames(2)
	_bow.level = level
	_bow.aim_target = goal if target == null else target.global_position + Vector3.UP * 0.5
	_bow.strike()
	_bow.level = 1
	await wait_physics_frames(frames)


func _choose() -> void:
	var index: int = _wheel.spells.find(_bow)

	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.point(Vector2.UP.rotated(TAU * index / _wheel.spells.size()) * SpellWheel.AIM_REACH)
	_wheel.press_cast()


func _press(action: StringName) -> void:
	_send(action, true)


func _release(action: StringName) -> void:
	_send(action, false)


func _send(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _learn(points: int) -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, points, _vitals)


## As tall as the bow is held: a level arrow finds them all.
func _goblin(ahead: float) -> Creature:
	return _spawn(ahead, 0.0, Creature.Species.GOBLIN)


func _spawn(
	ahead: float, aside: float = 0.0, species: Creature.Species = Creature.Species.BOAR
) -> Creature:
	var creature: Creature = Creature.new()
	var side: Vector3 = _bow.front().cross(Vector3.UP)

	creature.species = species
	creature.prey = _player
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = _player.global_position + _bow.front() * ahead + side * aside
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _bone(skeleton: Skeleton3D, bone: StringName) -> Vector3:
	return (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	)


func _is_hurt(creature: Creature) -> bool:
	return creature.vitals.value(HEALTH) < creature.vitals.maximum(HEALTH) - 0.01


func _arrows() -> Array[Node]:
	return get_tree().root.get_children().filter(is_instance_of.bind(MagicArrow))
