extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HOLD_BUFFER_SECONDS: float = 0.08
## Para o meio da segunda fatia de sete (o corte), a partir do topo.
const CLEAVE_WAY: Vector2 = Vector2(0.782, -0.623)

var _player: PlayerController
var _wheel: SpellWheel
var _fighter: UnarmedFighter
var _camera_yaw: PlayerCamera
var _explosion: ExplosionSpell
var _cleave: CleaveSpell
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _previous_accumulated_input: bool = true
var _is_left_button_held: bool = false


func before_all() -> void:
	_previous_accumulated_input = Input.use_accumulated_input
	Input.use_accumulated_input = false


func after_all() -> void:
	Input.use_accumulated_input = _previous_accumulated_input


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)

	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_wheel = _player.get_node("SpellWheel")
	_fighter = _player.get_node("UnarmedFighter")
	_camera_yaw = _player.get_node("CameraYaw")
	_explosion = _player.get_node("ExplosionSpell")
	_cleave = _player.get_node("CleaveSpell")
	_learn_every_spell()
	await wait_physics_frames(2)


func after_each() -> void:
	if _is_left_button_held:
		_send_left_click(false)

	Input.action_release(SpellWheel.WHEEL_ACTION)
	Input.action_release(SpellWheel.CAST_ACTION)
	Input.mouse_mode = _previous_mouse_mode
	await get_tree().process_frame
	await get_tree().process_frame


func test_holding_spell_wheel_action_opens_the_wheel() -> void:
	_send_wheel_action(true)
	await get_tree().process_frame

	assert_false(_wheel.is_open, "does not open immediately on press")

	await wait_seconds(SpellWheel.OPEN_HOLD_SECONDS + HOLD_BUFFER_SECONDS)

	assert_true(_wheel.is_open, "opens after holding past OPEN_HOLD_SECONDS")


func test_mouse_motion_while_open_lights_slice_without_turning_camera() -> void:
	var rotation_before: Vector3

	await _open_wheel_with_input()
	rotation_before = _camera_yaw.global_rotation

	_send_mouse_motion(Vector2(40.0, -120.0))
	await get_tree().process_frame

	assert_eq(_wheel.selected_index, 0, "pointing up lights the first slice")
	assert_eq(
		_camera_yaw.global_rotation, rotation_before, "camera yaw does not turn while wheel is open"
	)

	_send_mouse_motion(Vector2(240.0, 0.0))
	await get_tree().process_frame

	assert_eq(_wheel.selected_index, 1, "pointing to the right of it lights the second slice")
	assert_eq(
		_camera_yaw.global_rotation,
		rotation_before,
		"camera stays still across mouse moves while wheel is open"
	)


func test_left_click_while_open_charges_spell_without_punching() -> void:
	watch_signals(_fighter)
	watch_signals(_explosion)
	await _open_wheel_with_input()

	_send_mouse_motion(Vector2(0.0, -SpellWheel.AIM_REACH))
	await get_tree().process_frame

	_send_left_click(true)
	_send_wheel_action(false)
	await wait_physics_frames(2)

	assert_false(_wheel.is_open, "wheel closes when clicking to cast")
	assert_true(_explosion.is_charging, "left click starts charging the selected spell")
	assert_signal_emitted(_explosion, "charge_started")
	assert_false(_fighter.is_attacking(), "left click does not trigger an unarmed attack")
	assert_signal_not_emitted(_fighter, "move_started")


func test_full_charge_waits_for_click_release_on_explosion_and_cleave() -> void:
	watch_signals(_explosion)
	watch_signals(_cleave)
	await _open_wheel_with_input()

	_send_mouse_motion(Vector2(0.0, -SpellWheel.AIM_REACH))
	await get_tree().process_frame
	_send_left_click(true)
	_send_wheel_action(false)
	await get_tree().process_frame

	assert_true(_explosion.is_charging)

	_explosion.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS * 2.0
	await wait_physics_frames(4)

	assert_true(_explosion.is_charging, "explosion at full charge still waits for release")
	assert_signal_not_emitted(_explosion, "released")

	_send_left_click(false)
	await get_tree().process_frame

	assert_false(_explosion.is_charging)
	assert_null(_wheel.charging_spell)
	assert_signal_emitted(_explosion, "released")

	# A explosão leva a barra inteira; este teste é da entrada, não da mana.
	(_player.get_node("Vitals") as Vitals).refill()
	await _open_wheel_with_input()

	_send_mouse_motion(CLEAVE_WAY * SpellWheel.AIM_REACH)
	await get_tree().process_frame
	_send_left_click(true)
	_send_wheel_action(false)
	_send_left_click(false)
	await get_tree().process_frame
	_send_left_click(true)
	await get_tree().process_frame

	assert_true(_cleave.is_charging)

	_cleave.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS * 2.0
	await wait_physics_frames(4)

	assert_true(_cleave.is_charging, "cleave at full charge still waits for release")
	assert_signal_not_emitted(_cleave, "released")

	_send_left_click(false)
	await get_tree().process_frame

	assert_false(_cleave.is_charging)
	assert_null(_wheel.charging_spell)
	assert_signal_emitted(_cleave, "released")


func test_releasing_spell_wheel_without_click_cancels() -> void:
	watch_signals(_explosion)
	watch_signals(_cleave)
	await _open_wheel_with_input()

	_send_mouse_motion(Vector2(0.0, -SpellWheel.AIM_REACH))
	await get_tree().process_frame

	assert_eq(_wheel.selected_index, 0)

	_send_wheel_action(false)
	await get_tree().process_frame

	assert_false(_wheel.is_open, "releasing spell_wheel closes the wheel")
	assert_null(_wheel.charging_spell)
	assert_signal_not_emitted(_explosion, "charge_started")
	assert_signal_not_emitted(_cleave, "charge_started")


## A escolha do corte começava o risco: o mouse que acendia a fatia já riscava a tela.
func test_the_pick_click_arms_the_cut_and_the_next_held_click_draws_it() -> void:
	watch_signals(_cleave)
	watch_signals(_fighter)
	await _open_wheel_with_input()

	_send_mouse_motion(CLEAVE_WAY * SpellWheel.AIM_REACH)
	await get_tree().process_frame
	_send_left_click(true)
	await get_tree().process_frame
	_send_left_click(false)
	_send_wheel_action(false)
	await get_tree().process_frame

	assert_false(_cleave.is_charging, "picking does not start the stroke")
	assert_signal_not_emitted(_cleave, "charge_started")
	assert_true(_cleave.stroke.points.is_empty())

	_send_mouse_motion(Vector2(200.0, 0.0))
	await get_tree().process_frame

	assert_true(_cleave.stroke.points.is_empty(), "armed, the mouse draws nothing")

	_send_left_click(true)
	await get_tree().process_frame

	assert_true(_cleave.is_charging, "the new click held starts the stroke")

	_send_mouse_motion(Vector2(60.0, -20.0))
	_send_mouse_motion(Vector2(60.0, -20.0))
	await get_tree().process_frame

	assert_true(_cleave.stroke.is_drawn(), "dragging draws")

	_cleave.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS
	_send_left_click(false)
	await get_tree().process_frame

	assert_signal_emitted(_cleave, "released", "letting go fires")
	assert_false(_fighter.is_attacking(), "no click became a punch")


func _open_wheel_with_input() -> void:
	_send_wheel_action(true)
	await wait_seconds(SpellWheel.OPEN_HOLD_SECONDS + HOLD_BUFFER_SECONDS)

	assert_true(_wheel.is_open)


func _send_wheel_action(is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = SpellWheel.WHEEL_ACTION
	event.pressed = is_pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _send_mouse_motion(relative: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()

	event.relative = relative
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _send_left_click(is_pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()

	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = is_pressed
	_is_left_button_held = is_pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Depois da explosão (barra inteira) o corte ficava armado sem mana: a tela fechava, a faísca
## parada no meio e o clique não riscava nada até reabrir a roda.
func test_the_cut_without_mana_is_not_armed() -> void:
	var vitals: Vitals = _player.get_node("Vitals")

	vitals.spend(Vitals.Pool.MANA, vitals.value(Vitals.Pool.MANA) - 10.0)
	await _pick_the_cut()

	assert_false(_cleave.is_armed, "sem mana o corte não abre a cena do risco")
	assert_null(_wheel.armed_spell, "a roda não segura o mouse esperando o risco")


func test_a_cut_armed_that_loses_the_mana_leaves_the_cut_scene_on_the_click() -> void:
	var vitals: Vitals = _player.get_node("Vitals")

	await _pick_the_cut()

	assert_true(_cleave.is_armed)

	vitals.spend(Vitals.Pool.MANA, vitals.value(Vitals.Pool.MANA) - 10.0)
	_send_left_click(true)
	await get_tree().process_frame

	assert_false(_cleave.is_charging)
	assert_false(_cleave.is_armed, "o clique sem mana fecha a cena do corte")


func _pick_the_cut() -> void:
	await _open_wheel_with_input()

	_send_mouse_motion(CLEAVE_WAY * SpellWheel.AIM_REACH)
	await get_tree().process_frame
	_send_left_click(true)
	await get_tree().process_frame
	_send_left_click(false)
	_send_wheel_action(false)
	await get_tree().process_frame


func test_wheel_on_q_interact_on_f_inventory_on_e() -> void:
	var wheel_key: InputEventKey = InputMap.action_get_events(SpellWheel.WHEEL_ACTION)[0]
	var interact_key: InputEventKey = InputMap.action_get_events(&"interact")[0]

	assert_eq(wheel_key.physical_keycode, KEY_Q, "a roda de magias abre no Q (pedido do dono)")
	var inventory_key: InputEventKey = InputMap.action_get_events(&"inventory")[0]

	assert_eq(interact_key.physical_keycode, KEY_F, "interagir é o F")
	assert_eq(inventory_key.physical_keycode, KEY_E, "o E abre o inventário")


## These tests are about the wheel, not intelligence (test_hero_attributes): the hero gets what
## the explosion asks for.
func _learn_every_spell() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var asks: int = HeroAttributes.intelligence_for(&"ExplosionSpell") - HeroAttributes.START_LEVEL

	combat.unspent_points += asks
	combat.spend_points({HeroAttributes.Stat.INTELLIGENCE: asks})
