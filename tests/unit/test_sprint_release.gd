extends GutTest
## O botão de corrida (Shift) nunca pode ficar preso dentro do jogo quando o jogador não está mais
## segurando Shift — seja por soltura perdida pelo SO (ex.: Shift+Alt), foco perdido da janela ou
## pausa em tela/inventário/mapa.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STAMINA: Vitals.Pool = Vitals.Pool.STAMINA
const RUN_SPEED: float = PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN]
const SPRINT_SPEED: float = PlayerController.SPEED_BY_STANCE[PlayerController.Stance.SPRINT]

var _player: PlayerController
var _combat: PlayerCombat
var _vitals: Vitals


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node(^"PlayerCombat")
	_vitals = _player.get_node(^"Vitals")
	await wait_physics_frames(3)
	_combat.feel_fight(self)


func after_each() -> void:
	get_tree().paused = false
	_send_key(KEY_SHIFT, false, false)
	_send_key(KEY_CTRL, false, false)
	_send_key(KEY_W, false, false)
	_send_key(KEY_UP, false, false)
	for action: StringName in [&"sprint", &"walk", &"move_forward", &"dodge"]:
		Input.action_release(action)


## Cenário real no Windows: Shift foi apertado, mas a soltura de Shift foi engolida (ex.: Shift+Alt
## ao esquivar correndo). Quando o próximo evento de tecla (W) ou mouse chega com shift_pressed =
## false, o jogo deve soltar o sprint na hora — sem continuar correndo nem gastando estamina.
func test_missed_shift_release_heals_on_next_event_without_shift_modifier() -> void:
	_send_key(KEY_SHIFT, true, true)
	_send_key(KEY_W, true, true)
	await wait_physics_frames(30)

	assert_true(Input.is_action_pressed(&"sprint"), "correndo com Shift segurado")
	assert_gt(_ground_speed(), PlayerCombat.SPRINT_SPEED, "atingiu velocidade de sprint")

	# Simula Shift solto no SO sem evento KEY_SHIFT up: novo evento de W chega com shift_pressed=false.
	_send_key(KEY_W, true, false, true)
	await wait_physics_frames(20)

	assert_false(
		Input.is_action_pressed(&"sprint"), "evento sem modificador Shift solta o sprint preso"
	)
	assert_almost_eq(_ground_speed(), RUN_SPEED, 0.3, "volta à velocidade normal de W")

	var stamina_before: float = _vitals.value(STAMINA)
	for _i in 25:
		_combat.feel_fight(self)
		await wait_physics_frames(1)

	assert_gte(
		_vitals.value(STAMINA), stamina_before - 0.01, "segurando só W não gasta mais estamina"
	)


## Movimento de mouse com shift_pressed = false também cura um sprint preso.
func test_mouse_motion_without_shift_releases_stuck_sprint() -> void:
	_send_key(KEY_SHIFT, true, true)
	await wait_physics_frames(2)
	assert_true(Input.is_action_pressed(&"sprint"))

	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(4.0, 0.0)
	motion.shift_pressed = false
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await wait_physics_frames(2)

	assert_false(Input.is_action_pressed(&"sprint"), "mouse sem Shift solta sprint preso")


## Enquanto o jogador REALMENTE segura Shift (shift_pressed = true), mover o mouse e apertar W
## mantém o sprint funcionando normalmente.
func test_genuine_held_shift_keeps_sprinting() -> void:
	_send_key(KEY_SHIFT, true, true)
	_send_key(KEY_W, true, true)
	await wait_physics_frames(15)

	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(4.0, 0.0)
	motion.shift_pressed = true
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await wait_physics_frames(20)

	assert_true(Input.is_action_pressed(&"sprint"), "Shift realmente segurado continua correndo")
	assert_almost_eq(_ground_speed(), SPRINT_SPEED, 0.4)


## Perder foco da janela ou pausar o jogo (inventário/mapa) solta o sprint para não voltar preso.
func test_focus_loss_and_pause_release_held_sprint() -> void:
	_send_key(KEY_SHIFT, true, true)
	await wait_physics_frames(2)
	assert_true(Input.is_action_pressed(&"sprint"))

	_player.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_physics_frames(2)
	assert_false(Input.is_action_pressed(&"sprint"), "perder foco solta sprint")

	_send_key(KEY_SHIFT, true, true)
	await wait_physics_frames(2)
	assert_true(Input.is_action_pressed(&"sprint"))

	get_tree().paused = true
	await wait_process_frames(2)
	get_tree().paused = false
	await wait_physics_frames(2)
	assert_false(Input.is_action_pressed(&"sprint"), "pausar (tela/inventário/mapa) solta sprint")


## Se a janela perder o foco, soltar apenas o modificador deixa W correndo a 5,2 m/s.
func test_focus_loss_also_ends_forward_travel_until_a_new_press() -> void:
	_send_key(KEY_SHIFT, true, true)
	_send_key(KEY_W, true, true)
	await wait_physics_frames(35)
	assert_gt(_ground_speed(), PlayerCombat.SPRINT_SPEED)

	_player.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_physics_frames(60)

	assert_false(Input.is_action_pressed(&"sprint"))
	assert_false(Input.is_action_pressed(&"move_forward"))
	assert_lt(_ground_speed(), 0.05)
	assert_eq(_player._stance, PlayerController.Stance.IDLE)

	_send_key(KEY_W, true, false)
	await wait_physics_frames(30)
	assert_almost_eq(_ground_speed(), RUN_SPEED, 0.3)


func test_pause_clears_both_bindings_of_the_same_direction() -> void:
	_send_key(KEY_W, true, false)
	_send_key(KEY_UP, true, false)
	await wait_physics_frames(30)
	assert_almost_eq(_ground_speed(), RUN_SPEED, 0.3)
	get_tree().paused = true
	await wait_process_frames(2)
	get_tree().paused = false
	await wait_physics_frames(40)

	assert_false(Input.is_action_pressed(&"move_forward"))
	assert_false(Input.is_physical_key_pressed(KEY_UP))
	assert_false(Input.is_physical_key_pressed(KEY_W))
	assert_lt(_ground_speed(), 0.05)


## O clique pode chegar entre a soltura real e a primeira freada da física.
func test_released_sprint_does_not_turn_a_fresh_click_into_a_running_cut() -> void:
	var fighter: UnarmedFighter = _player.get_node(^"UnarmedFighter")
	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	_send_key(KEY_SHIFT, true, true)
	_send_key(KEY_W, true, true)
	await wait_physics_frames(45)
	_send_key(KEY_SHIFT, false, false)
	_send_key(KEY_W, false, false)

	assert_false(Input.is_action_pressed(&"sprint"))
	assert_false(Input.is_action_pressed(&"move_forward"))
	assert_gt(_ground_speed(), UnarmedFighter.RUNNING_CUT_SPEED)
	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	assert_true(fighter.is_attacking())
	assert_false(FighterMoves.RUNNING_MOVES.has(fighter.current_move()))


func test_focus_loss_during_pause_clears_keys_pressed_inside_the_menu() -> void:
	get_tree().paused = true
	_send_key(KEY_SHIFT, true, true)
	_send_key(KEY_UP, true, true)
	_player.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	get_tree().paused = false
	await wait_physics_frames(30)

	assert_false(Input.is_action_pressed(&"sprint"))
	assert_false(Input.is_action_pressed(&"move_forward"))
	assert_lt(_ground_speed(), 0.05)
	assert_eq(_player._stance, PlayerController.Stance.IDLE)


func _send_key(code: Key, pressed: bool, shift: bool, echo: bool = false) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	ev.shift_pressed = shift
	ev.echo = echo
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _ground_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()
