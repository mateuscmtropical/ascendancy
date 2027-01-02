extends GutTest
## The held end and the flick of the blade after the last blow of a sword combo (ComboFinish, the
## owner's reference video, 26/12): the clips join blow and guard, and nothing waits for them.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const PRESS_FRAMES: int = 6
const PATIENCE_FRAMES: int = 400
const JOINT_TOLERANCE: float = 0.08
const HELD_SECONDS: float = 0.3
const HELD_TOLERANCE: float = 0.05
const WALK_ACTION: StringName = &"move_forward"

var _player: PlayerController
var _fighter: UnarmedFighter
var _model: CharacterModel


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_fighter = _player.get_node("UnarmedFighter")
	_model = _player.get_node("CharacterModel")
	(_player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(2)


func after_each() -> void:
	Input.action_release(WALK_ACTION)
	Engine.time_scale = 1.0


func test_each_clip_joins_its_blow_and_ends_in_a_guard() -> void:
	var poser: MeleePoser = MeleePoser.new()
	var guards: Array[Vector3] = []

	add_child_autofree(poser)

	for guard: StringName in [
		&"melee/Sword_Idle",
		&"melee/Sword_Idle_Free",
		&"melee/Sword_Idle_2H",
		&"melee/Dual_Idle",
		&"twin/Guard",
		&"twin/Guard_Spears",
		&"melee/Guard_Heavy_2H",
	]:
		poser.pose(guard, 0.0)
		guards.append(poser.blade_point(0.5))

	for blow: StringName in ComboFinish.FINISHES.keys() + _flow_ends():
		var finish: Array = ComboFinish.FINISHES.get(blow, SwordFlow.finish_of(blow))
		var held: Array[Vector3]
		var ended: Vector3

		assert_true(poser.has_clip(blow), blow)
		assert_true(poser.has_clip(finish[1]), finish[1])
		poser.pose(blow, finish[0])
		held = _marks_of(poser)
		poser.pose(finish[1], 0.0)

		for mark in held.size():
			assert_lt(
				held[mark].distance_to(_marks_of(poser)[mark]),
				JOINT_TOLERANCE,
				"%s %s" % [blow, held[mark] - _marks_of(poser)[mark]]
			)

		poser.pose(finish[1], HELD_SECONDS)
		assert_lt(held[0].distance_to(_marks_of(poser)[0]), HELD_TOLERANCE, "%s held" % blow)
		poser.pose(finish[1], poser.length_of(finish[1]))
		ended = poser.blade_point(0.5)
		assert_true(
			guards.any(func(at: Vector3) -> bool: return at.distance_to(ended) < JOINT_TOLERANCE),
			"%s ends in a guard" % finish[1]
		)


func test_the_combo_ends_with_the_gesture_and_then_the_guard() -> void:
	await _cut_through()

	assert_true(await _comes_to(_is_finishing), "the held end")
	assert_true(
		await _comes_to(func() -> bool: return _model.current_animation().contains("_Idle")),
		"the guard after it"
	)
	assert_true(_fighter.is_on_guard() or not _fighter.is_attacking())


func test_the_next_attack_does_not_wait_for_the_gesture() -> void:
	await _cut_through()
	await _comes_to(_is_finishing)
	await _comes_to(func() -> bool: return not _fighter.is_attacking())
	assert_true(_is_finishing(), "the gesture outlives the blow")
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	await wait_physics_frames(2)

	assert_true(_fighter.is_attacking())
	assert_eq(_model.current_animation(), _fighter.animation_of(_fighter.current_move()))


func test_a_step_and_a_roll_take_the_body_at_once() -> void:
	var dodge: PlayerDodge = _player.get_node("PlayerDodge")

	await _cut_through()
	await _comes_to(_is_finishing)
	await _comes_to(func() -> bool: return not _fighter.is_attacking())
	Input.action_press(WALK_ACTION)
	await wait_physics_frames(3)
	assert_false(_is_finishing(), "walking")
	Input.action_release(WALK_ACTION)

	await _cut_through()
	await _comes_to(_is_finishing)
	dodge.start(Vector3.RIGHT)
	await wait_physics_frames(2)
	assert_true(dodge.is_rolling())
	assert_false(_is_finishing(), "rolling")


func test_who_goes_on_walking_does_not_stop_for_it() -> void:
	Input.action_press(WALK_ACTION)
	await _cut_through()

	for _frame in 60:
		await wait_physics_frames(1)
		assert_false(_is_finishing())


func _is_finishing() -> bool:
	return _model.current_animation().contains("/Finish_")


## The last cut of each combo of the one-handed sword (SwordFlow).
func _flow_ends() -> Array:
	return SwordFlow.every_clip().filter(
		func(clip: StringName) -> bool: return not SwordFlow.finish_of(clip).is_empty()
	)


## Presses until the last blow of the combo starts.
func _cut_through() -> void:
	for frame in PATIENCE_FRAMES:
		if frame % PRESS_FRAMES == 0:
			_fighter.request_attack(UnarmedFighter.Attack.SLASH)

		await wait_physics_frames(1)

		if _fighter.is_attacking() and _fighter.is_combo_end:
			return


func _comes_to(state: Callable) -> bool:
	for _frame in PATIENCE_FRAMES:
		if state.call():
			return true

		await wait_physics_frames(1)

	return false


## Hips, feet and the blade.
func _marks_of(poser: MeleePoser) -> Array[Vector3]:
	return [
		poser.bone_origin(&"pelvis"),
		poser.bone_origin(&"foot_l"),
		poser.bone_origin(&"foot_r"),
		poser.blade_point(0.5),
	]
