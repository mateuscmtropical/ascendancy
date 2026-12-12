extends GutTest
## Um golpe apertado no meio do saque da arma não se perde (F08 da comparação com Elden Ring): fica
## guardado e sai quando a mão pega o cabo; depois da pegada sai na hora.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _hands: WeaponHands
var _fighter: UnarmedFighter


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_hands = _player.get_node("WeaponHands")
	_fighter = _player.get_node("UnarmedFighter")
	await wait_physics_frames(5)


func test_an_attack_pressed_before_the_grab_comes_out_at_the_grab() -> void:
	_hands.toggle_drawn()
	_hands.take_input(_press(&"attack_punch"), true)

	assert_false(_fighter.is_attacking(), "sem a arma na mão o golpe espera")

	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.1)

	assert_true(_hands.is_armed())
	assert_true(_fighter.is_attacking(), "o golpe guardado sai quando a arma arma")
	assert_eq(_fighter.current_attack(), UnarmedFighter.Attack.SLASH, "e é o corte da espada")
	assert_false(_hands.is_switching(), "o resto do saque é cortado pelo golpe")


func test_an_attack_pressed_after_the_grab_comes_out_at_once() -> void:
	_hands.toggle_drawn()
	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.1)

	assert_true(_hands.is_switching(), "o clipe do saque ainda corre")

	_hands.take_input(_press(&"attack_punch"), true)

	assert_true(_fighter.is_attacking())
	assert_false(_hands.is_switching())


func test_a_draw_with_no_attack_asked_ends_in_the_guard() -> void:
	_hands.toggle_drawn()
	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.1)

	assert_true(_hands.is_armed())
	assert_true(_hands.is_switching(), "o saque acaba o clipe dele")
	assert_false(_fighter.is_attacking())


func test_an_attack_pressed_while_sheathing_or_in_the_air_is_not_kept() -> void:
	_hands.set_armed(true)
	_hands.toggle_drawn()
	_hands.take_input(_press(&"attack_punch"), true)
	await wait_seconds(WeaponPoses.SHEATHE_GRAB_SECONDS + 0.1)

	assert_false(_fighter.is_attacking(), "guardando a arma não sai golpe")

	await wait_seconds(1.5)
	_hands.toggle_drawn()
	_hands.take_input(_press(&"attack_punch"), false)
	await wait_seconds(WeaponPoses.DRAW_GRAB_SECONDS + 0.1)

	assert_false(_fighter.is_attacking(), "sem poder atacar (no ar) o pedido não fica guardado")


func _press(action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = true

	return event
