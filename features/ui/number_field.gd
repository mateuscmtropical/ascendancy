class_name NumberField
extends LineEdit
## A number that a click turns into a field: only digits go in, never past top. Enter or a click
## elsewhere chooses it, Esc gives the old number back (like the value boxes of Unity and Blender).

signal chosen(amount: int)

var top: int = 0

var _shown: int = 0


func _init(top_amount: int) -> void:
	top = top_amount
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	focus_mode = Control.FOCUS_CLICK
	select_all_on_focus = true
	context_menu_enabled = false
	text_changed.connect(_keep_number)
	text_submitted.connect(func(_text: String) -> void: release_focus())
	focus_exited.connect(_choose)


func _input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton

	if not has_focus():
		return

	if event.is_action_pressed(LevelUpNotice.CLOSE_ACTION):
		get_viewport().set_input_as_handled()
		text = str(_shown)
		release_focus()
	elif click != null and click.pressed and not get_global_rect().has_point(click.position):
		release_focus()


static func is_typing(near: Node) -> bool:
	return near.get_viewport().gui_get_focus_owner() is NumberField


func show_amount(amount: int) -> void:
	_shown = amount
	text = str(amount)


func _keep_number(typed: String) -> void:
	var digits: String = ""

	for letter in typed:
		digits += letter if letter >= "0" and letter <= "9" else ""

	if digits.to_int() > top:
		digits = str(top)

	if digits != typed:
		text = digits
		caret_column = digits.length()


func _choose() -> void:
	if text.is_empty() or text.to_int() == _shown:
		text = str(_shown)
	else:
		chosen.emit(text.to_int())
