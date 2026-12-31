class_name SprintGuard
extends Node
## Impede que as ações de modificador de movimento (`sprint` / Shift e `walk` / Ctrl) fiquem presas
## dentro do Godot quando o sistema operacional engole o evento de soltura (ex.: `Shift + Alt` ao
## esquivar correndo no Windows, Alt+Tab, perda de foco da janela ou abertura de tela pausada).
## Cruza o estado da ação com `event.shift_pressed` / `event.ctrl_pressed` dos eventos reais de
## teclado/mouse e solta em perda de foco ou pausa, sem interferir em testes que chamam
## `Input.action_press()` diretamente.

const SPRINT_ACTION: StringName = &"sprint"
const WALK_ACTION: StringName = &"walk"
const DIRECTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]

var _sprint_from_key: bool = false
var _walk_from_key: bool = false
var _releasing: bool = false


func _ready() -> void:
	name = &"SprintGuard"


func _notification(what: int) -> void:
	if (
		what == NOTIFICATION_APPLICATION_FOCUS_OUT
		or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT
		or what == NOTIFICATION_PAUSED
	):
		_release_if_pressed(SPRINT_ACTION, KEY_SHIFT)
		_release_if_pressed(WALK_ACTION, KEY_CTRL)
		for action in DIRECTIONS:
			_release_direction(action)


## Limpa também as teclas físicas. Uma direção pode estar em W e na seta ao mesmo tempo.
func _release_direction(action: StringName) -> void:
	if not Input.is_action_pressed(action):
		return

	for binding in InputMap.action_get_events(action):
		var key := binding as InputEventKey

		if key != null:
			var code: Key = (
				key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			)
			_release_if_pressed(action, code)


func _input(event: InputEvent) -> void:
	if _releasing:
		return

	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey

		if key.is_action(SPRINT_ACTION):
			_sprint_from_key = key.pressed
		if key.is_action(WALK_ACTION):
			_walk_from_key = key.pressed

	if not event is InputEventWithModifiers:
		return

	var mods: InputEventWithModifiers = event as InputEventWithModifiers

	if (
		not _is_key(event, KEY_SHIFT)
		and Input.is_action_pressed(SPRINT_ACTION)
		and _action_uses_key(SPRINT_ACTION, KEY_SHIFT)
		and _is_keyboard_held(_sprint_from_key, KEY_SHIFT)
		and not mods.shift_pressed
	):
		_release_if_pressed(SPRINT_ACTION, KEY_SHIFT)

	if (
		not _is_key(event, KEY_CTRL)
		and Input.is_action_pressed(WALK_ACTION)
		and _action_uses_key(WALK_ACTION, KEY_CTRL)
		and _is_keyboard_held(_walk_from_key, KEY_CTRL)
		and not mods.ctrl_pressed
	):
		_release_if_pressed(WALK_ACTION, KEY_CTRL)


func _physics_process(_delta: float) -> void:
	if (
		_sprint_from_key
		and Input.is_action_pressed(SPRINT_ACTION)
		and not Input.is_physical_key_pressed(KEY_SHIFT)
		and not Input.is_key_pressed(KEY_SHIFT)
	):
		_release_if_pressed(SPRINT_ACTION, KEY_SHIFT)

	if (
		_walk_from_key
		and Input.is_action_pressed(WALK_ACTION)
		and not Input.is_physical_key_pressed(KEY_CTRL)
		and not Input.is_key_pressed(KEY_CTRL)
	):
		_release_if_pressed(WALK_ACTION, KEY_CTRL)


func _release_if_pressed(action: StringName, code: Key) -> void:
	if action == SPRINT_ACTION:
		_sprint_from_key = false
	elif action == WALK_ACTION:
		_walk_from_key = false

	var key_stuck: bool = Input.is_physical_key_pressed(code) or Input.is_key_pressed(code)

	if not Input.is_action_pressed(action) and not key_stuck:
		return

	_releasing = true
	Input.action_release(action)
	if key_stuck:
		var up: InputEventKey = InputEventKey.new()

		up.physical_keycode = code
		up.keycode = code
		up.pressed = false
		Input.parse_input_event(up)
	_releasing = false


static func _is_keyboard_held(from_key: bool, code: Key) -> bool:
	return from_key or Input.is_physical_key_pressed(code) or Input.is_key_pressed(code)


static func _is_key(event: InputEvent, code: Key) -> bool:
	var key: InputEventKey = event as InputEventKey

	return key != null and (key.physical_keycode == code or key.keycode == code)


static func _action_uses_key(action: StringName, code: Key) -> bool:
	for bound: InputEvent in InputMap.action_get_events(action):
		var key: InputEventKey = bound as InputEventKey

		if key != null and (key.physical_keycode == code or key.keycode == code):
			return true

	return false
