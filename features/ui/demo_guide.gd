class_name DemoGuide
extends CanvasLayer
## Short English controls and combat tip HUD overlay for the Forsworn Keep demo.
## Styled in dark parchment and antique gold, scaled by viewport.y / 1080.0,
## non-blocking (MOUSE_FILTER_IGNORE) so it never steals clicks or pauses combat.
## Auto-shows briefly on demo entry, fades out gently, and toggles anytime via H / F1.

const TITLE_FONT: FontFile = preload("res://art/fonts/IMFellEnglishSC.ttf")
const BODY_FONT: FontFile = preload("res://art/fonts/IMFellEnglish-Regular.ttf")
const LAYER: int = 8
const REFERENCE_HEIGHT: float = 1080.0
const AUTO_HIDE_SECONDS: float = 10.0
const FADE_IN_SECONDS: float = 0.35
const FADE_OUT_SECONDS: float = 0.8
const TOGGLE_KEYS: Array[Key] = [KEY_H, KEY_F1]
const TITLE_TEXT: String = "CONTROLS"
const COMBAT_TIP: String = "Time your guard or dash to counter. Break shields with heavy blows."
const FOOTER_TEXT: String = "Press H or F1 to hide"
const PILL_TEXT: String = "[H] Controls"
const CARD_WIDTH: float = 430.0
const TOP_MARGIN: float = 64.0
const RIGHT_MARGIN: float = 34.0
const PILL_WIDTH: float = 138.0
const PILL_HEIGHT: float = 34.0
const PANEL_BG: Color = Color(0.08, 0.07, 0.11, 0.86)
const PANEL_BORDER: Color = Color(0.86, 0.71, 0.42, 0.88)
const RULE_COLOR: Color = Color(0.86, 0.71, 0.42, 0.45)
const TITLE_COLOR: Color = Color(0.97, 0.88, 0.66, 1.0)
const INK_COLOR: Color = Color("eee4d0")
const KEY_COLOR: Color = Color(0.96, 0.82, 0.5, 1.0)
const TIP_COLOR: Color = Color(0.94, 0.88, 0.74, 0.94)
const MUTED_COLOR: Color = Color(0.82, 0.76, 0.66, 0.78)
const MOUSE_LABELS: Dictionary[MouseButton, String] = {
	MOUSE_BUTTON_LEFT: "LMB",
	MOUSE_BUTTON_RIGHT: "RMB",
	MOUSE_BUTTON_MIDDLE: "MMB",
}
const KEY_ALIASES: Dictionary[String, String] = {
	"Escape": "Esc",
}

var show_hint_pill: bool = true

var _root: Control = Control.new()
var _card: PanelContainer = PanelContainer.new()
var _pill: PanelContainer = PanelContainer.new()
var _rows_grid: GridContainer = GridContainer.new()
var _title_label: Label = Label.new()
var _tip_label: Label = Label.new()
var _footer_label: Label = Label.new()
var _pill_label: Label = Label.new()
var _fade: Tween
var _auto_hide_left: float = -1.0
var _is_shown: bool = false


func _init() -> void:
	name = "DemoGuide"
	layer = LAYER


func _ready() -> void:
	_build()
	_populate_rows()
	_apply_mouse_ignore(self)
	_card.visible = false
	_card.modulate.a = 0.0
	_pill.visible = show_hint_pill
	get_viewport().size_changed.connect(_fit)
	_fit()


func _process(delta: float) -> void:
	if _auto_hide_left <= 0.0:
		return

	_auto_hide_left -= delta
	if _auto_hide_left <= 0.0:
		_auto_hide_left = -1.0
		hide_guide(false)


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey

	if key == null or not key.pressed or key.echo:
		return

	if not (key.physical_keycode in TOGGLE_KEYS or key.keycode in TOGGLE_KEYS):
		return

	if NumberField.is_typing(self):
		return

	get_viewport().set_input_as_handled()
	toggle()


## Reads the primary keyboard or mouse binding of an InputMap action.
static func binding_of(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			var mouse: InputEventMouseButton = event as InputEventMouseButton
			return MOUSE_LABELS.get(mouse.button_index, "Mouse %d" % mouse.button_index)

		if event is InputEventKey:
			var key: InputEventKey = event as InputEventKey
			var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			var text: String = OS.get_keycode_string(code)
			return KEY_ALIASES.get(text, text)

	return "?"


## Builds the concise English controls list verified from project.godot bindings.
static func controls_rows() -> Array[Array]:
	var move: String = "%s%s%s%s" % [
		binding_of(&"move_forward"),
		binding_of(&"move_left"),
		binding_of(&"move_back"),
		binding_of(&"move_right"),
	]

	return [
		["Move / Sprint", "%s / %s" % [move, binding_of(&"sprint")]],
		["Dash", binding_of(&"dodge")],
		["Light / Heavy Attack", "%s (Tap / Hold)" % binding_of(&"attack_punch")],
		["Block / Parry", binding_of(&"attack_kick")],
		["Lock-On", binding_of(&"lock_target")],
		["Quick Consumables", "Hold %s" % binding_of(&"quick_use")],
		["Spells", "Hold %s" % binding_of(&"spell_wheel")],
		["Inventory", binding_of(&"inventory")],
		["Level Up", binding_of(&"level_up")],
		["Interact", binding_of(&"interact")],
		["Pause / Settings", binding_of(&"toggle_menu")],
	]


func is_shown() -> bool:
	return _is_shown


## Shows the guide briefly and gently fades it out after `seconds`.
func show_briefly(seconds: float = AUTO_HIDE_SECONDS) -> void:
	_auto_hide_left = maxf(seconds, 0.01)
	_show_card()


## Opens the guide until toggled off manually.
func show_guide() -> void:
	_auto_hide_left = -1.0
	_show_card()


## Hides the guide immediately or with a gentle fade.
func hide_guide(immediate: bool = false) -> void:
	_auto_hide_left = -1.0
	_is_shown = false
	_kill_fade()
	_pill.visible = show_hint_pill

	if immediate or not _card.visible:
		_card.modulate.a = 0.0
		_card.visible = false
		return

	_fade = create_tween()
	_fade.tween_property(_card, "modulate:a", 0.0, FADE_OUT_SECONDS)
	_fade.tween_callback(_card.hide)


func dismiss() -> void:
	hide_guide(true)


func toggle() -> void:
	if _is_shown:
		hide_guide(true)
	else:
		show_guide()


## Concatenated rendered text of the card (for verification and tests).
func rendered_text() -> String:
	var parts: PackedStringArray = []

	for node: Node in _card.find_children("*", "Label", true, false):
		parts.append((node as Label).text)

	return "\n".join(parts)


func _show_card() -> void:
	_is_shown = true
	_kill_fade()
	_card.visible = true
	_pill.visible = false
	_fade = create_tween()
	_fade.tween_property(_card, "modulate:a", 1.0, FADE_IN_SECONDS)


func _kill_fade() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null


func _build() -> void:
	var layout: VBoxContainer = VBoxContainer.new()
	var top_rule: ColorRect = ColorRect.new()
	var bottom_rule: ColorRect = ColorRect.new()
	var pill_box: MarginContainer = MarginContainer.new()

	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(_root)

	_card.add_theme_stylebox_override(&"panel", _panel_style(22.0, 16.0))
	_root.add_child(_card)

	layout.add_theme_constant_override(&"separation", 10)
	_card.add_child(layout)

	_title_label.text = TITLE_TEXT
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_override(&"font", TITLE_FONT)
	_title_label.add_theme_font_size_override(&"font_size", 26)
	_title_label.add_theme_color_override(&"font_color", TITLE_COLOR)
	layout.add_child(_title_label)

	top_rule.color = RULE_COLOR
	top_rule.custom_minimum_size = Vector2(0.0, 2.0)
	layout.add_child(top_rule)

	_rows_grid.columns = 2
	_rows_grid.add_theme_constant_override(&"h_separation", 20)
	_rows_grid.add_theme_constant_override(&"v_separation", 6)
	layout.add_child(_rows_grid)

	bottom_rule.color = RULE_COLOR
	bottom_rule.custom_minimum_size = Vector2(0.0, 2.0)
	layout.add_child(bottom_rule)

	_tip_label.text = COMBAT_TIP
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.add_theme_font_override(&"font", BODY_FONT)
	_tip_label.add_theme_font_size_override(&"font_size", 18)
	_tip_label.add_theme_color_override(&"font_color", TIP_COLOR)
	layout.add_child(_tip_label)

	_footer_label.text = FOOTER_TEXT
	_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_label.add_theme_font_override(&"font", BODY_FONT)
	_footer_label.add_theme_font_size_override(&"font_size", 15)
	_footer_label.add_theme_color_override(&"font_color", MUTED_COLOR)
	layout.add_child(_footer_label)

	_pill.add_theme_stylebox_override(&"panel", _panel_style(12.0, 5.0))
	_root.add_child(_pill)
	_pill.add_child(pill_box)
	_pill_label.text = PILL_TEXT
	_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pill_label.add_theme_font_override(&"font", TITLE_FONT)
	_pill_label.add_theme_font_size_override(&"font_size", 17)
	_pill_label.add_theme_color_override(&"font_color", TITLE_COLOR)
	pill_box.add_child(_pill_label)


func _populate_rows() -> void:
	for row: Array in controls_rows():
		var action_label: Label = Label.new()
		var key_label: Label = Label.new()

		action_label.text = String(row[0])
		action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_label.add_theme_font_override(&"font", BODY_FONT)
		action_label.add_theme_font_size_override(&"font_size", 18)
		action_label.add_theme_color_override(&"font_color", INK_COLOR)

		key_label.text = String(row[1])
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_label.add_theme_font_override(&"font", BODY_FONT)
		key_label.add_theme_font_size_override(&"font_size", 18)
		key_label.add_theme_color_override(&"font_color", KEY_COLOR)

		_rows_grid.add_child(action_label)
		_rows_grid.add_child(key_label)


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale_by: float = screen.y / REFERENCE_HEIGHT
	var unscaled_width: float = screen.x / maxf(scale_by, 0.001)

	_root.scale = Vector2(scale_by, scale_by)
	_card.custom_minimum_size.x = CARD_WIDTH
	_card.size.x = CARD_WIDTH
	_card.position = Vector2(unscaled_width - CARD_WIDTH - RIGHT_MARGIN, TOP_MARGIN)
	_pill.custom_minimum_size = Vector2(PILL_WIDTH, PILL_HEIGHT)
	_pill.size = Vector2(PILL_WIDTH, PILL_HEIGHT)
	_pill.position = Vector2(unscaled_width - PILL_WIDTH - RIGHT_MARGIN, TOP_MARGIN)


static func _panel_style(pad_x: float, pad_y: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()

	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y

	return style


static func _apply_mouse_ignore(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	for child: Node in node.get_children():
		_apply_mouse_ignore(child)
