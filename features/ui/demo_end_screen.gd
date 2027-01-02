class_name DemoEndScreen
extends CanvasLayer
## End-of-demo completion screen for the Forsworn Keep demo.
## Opens cleanly after defeating Aldric and completing the LightPassage portal exit,
## presents run stats and choices (Keep Exploring, Replay the Keep, Quit Game),
## frees the mouse via AdminPanel.MOUSE_GROUP, and blocks player input while open.

signal keep_exploring
signal replay_requested
signal quit_requested

const TITLE_FONT: FontFile = preload("res://art/fonts/IMFellEnglishSC.ttf")
const BODY_FONT: FontFile = preload("res://art/fonts/IMFellEnglish-Regular.ttf")
const LAYER: int = 20
const REFERENCE_HEIGHT: float = 1080.0
const CARD_WIDTH: float = 760.0
const FADE_SECONDS: float = 0.45
const TITLE_TEXT: String = "CHAPTER ZERO COMPLETE"
const SUBTITLE_TEXT: String = (
	"Aldric, the Forsworn Knight, has fallen, and the sealed keep stands open at last. "
	+ "Beyond these gates lies the rest of the first floor."
)
const DEFAULT_BOSS_NAME: String = "Aldric, the Forsworn Knight"
const KEEP_EXPLORING_TEXT: String = "Keep Exploring"
const REPLAY_TEXT: String = "Replay the Keep"
const QUIT_TEXT: String = "Quit Game"
const DIM_COLOR: Color = Color(0.04, 0.03, 0.06, 0.72)
const PANEL_BG: Color = Color(0.08, 0.07, 0.11, 0.94)
const PANEL_BORDER: Color = Color(0.86, 0.71, 0.42, 0.95)
const RULE_COLOR: Color = Color(0.86, 0.71, 0.42, 0.55)
const TITLE_COLOR: Color = Color(0.98, 0.9, 0.7, 1.0)
const SUBTITLE_COLOR: Color = Color("e8dec8")
const STAT_LABEL_COLOR: Color = Color(0.82, 0.76, 0.65, 0.92)
const STAT_VALUE_COLOR: Color = Color(0.98, 0.88, 0.62, 1.0)
const BUTTON_BG: Color = Color(0.18, 0.15, 0.24, 1.0)
const BUTTON_HOVER_BG: Color = Color(0.31, 0.25, 0.39, 1.0)
const BUTTON_BORDER: Color = Color(0.86, 0.71, 0.42, 1.0)
const BUTTON_HOVER_BORDER: Color = Color(1.0, 0.86, 0.55, 1.0)

@export var player: PlayerController

var keep_exploring_button: Button = Button.new()
var replay_button: Button = Button.new()
var quit_button: Button = Button.new()

var _blocker: ColorRect = ColorRect.new()
var _root: Control = Control.new()
var _card: PanelContainer = PanelContainer.new()
var _title_label: Label = Label.new()
var _subtitle_label: Label = Label.new()
var _time_value: Label = Label.new()
var _falls_value: Label = Label.new()
var _boss_value: Label = Label.new()
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _fade: Tween
var _is_open: bool = false


func _init() -> void:
	name = "DemoEndScreen"
	layer = LAYER


func _ready() -> void:
	add_to_group(AdminPanel.MOUSE_GROUP)
	_build()
	visible = false
	get_viewport().size_changed.connect(_fit)
	_fit()


func _input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed(&"toggle_menu"):
		get_viewport().set_input_as_handled()


static func format_duration(seconds: float) -> String:
	var total: int = maxi(int(floor(seconds)), 0)
	var minutes: int = total / 60
	var remainder: int = total % 60

	return "%02d:%02d" % [minutes, remainder]


func is_open() -> bool:
	return _is_open


func open(
	clear_seconds: float, falls: int, boss_name: String = DEFAULT_BOSS_NAME
) -> void:
	_time_value.text = format_duration(clear_seconds)
	_falls_value.text = str(maxi(falls, 0))
	_boss_value.text = boss_name
	_is_open = true
	visible = true
	_fit()

	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if is_instance_valid(player):
		player.is_input_enabled = false

	_kill_fade()
	_blocker.modulate.a = 0.0
	_card.modulate.a = 0.0
	_fade = create_tween().set_parallel()
	_fade.tween_property(_blocker, "modulate:a", 1.0, FADE_SECONDS)
	_fade.tween_property(_card, "modulate:a", 1.0, FADE_SECONDS)


func close(restore_input: bool = true) -> void:
	if not _is_open:
		return

	_is_open = false
	_kill_fade()
	visible = false

	if restore_input and is_instance_valid(player):
		player.is_input_enabled = true

	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not AdminPanel.others_hold_mouse(self):
		Input.mouse_mode = _mouse_mode_before


func clear_time_text() -> String:
	return _time_value.text


func falls_text() -> String:
	return _falls_value.text


func boss_text() -> String:
	return _boss_value.text


func summary_text() -> String:
	var parts: PackedStringArray = []

	for node: Node in _card.find_children("*", "Label", true, false):
		parts.append((node as Label).text)

	return "\n".join(parts)


func _on_keep_exploring_pressed() -> void:
	close(true)
	keep_exploring.emit()


func _on_replay_pressed() -> void:
	close(true)
	replay_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()
	GameExit.quit()


func _kill_fade() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null


func _build() -> void:
	var layout: VBoxContainer = VBoxContainer.new()
	var top_rule: ColorRect = ColorRect.new()
	var bottom_rule: ColorRect = ColorRect.new()
	var stats: GridContainer = GridContainer.new()
	var buttons: HBoxContainer = HBoxContainer.new()

	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.color = DIM_COLOR
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_blocker)

	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_card.add_theme_stylebox_override(&"panel", _panel_style())
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_card)

	layout.add_theme_constant_override(&"separation", 20)
	_card.add_child(layout)

	_title_label.text = TITLE_TEXT
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_override(&"font", TITLE_FONT)
	_title_label.add_theme_font_size_override(&"font_size", 46)
	_title_label.add_theme_color_override(&"font_color", TITLE_COLOR)
	layout.add_child(_title_label)

	top_rule.color = RULE_COLOR
	top_rule.custom_minimum_size = Vector2(0.0, 2.0)
	layout.add_child(top_rule)

	_subtitle_label.text = SUBTITLE_TEXT
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_override(&"font", BODY_FONT)
	_subtitle_label.add_theme_font_size_override(&"font_size", 24)
	_subtitle_label.add_theme_color_override(&"font_color", SUBTITLE_COLOR)
	layout.add_child(_subtitle_label)

	stats.columns = 2
	stats.add_theme_constant_override(&"h_separation", 36)
	stats.add_theme_constant_override(&"v_separation", 12)
	layout.add_child(stats)
	_add_stat_row(stats, "Clear Time", _time_value)
	_add_stat_row(stats, "Falls", _falls_value)
	_add_stat_row(stats, "Boss Defeated", _boss_value)

	bottom_rule.color = RULE_COLOR
	bottom_rule.custom_minimum_size = Vector2(0.0, 2.0)
	layout.add_child(bottom_rule)

	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 20)
	layout.add_child(buttons)

	_setup_button(keep_exploring_button, KEEP_EXPLORING_TEXT, _on_keep_exploring_pressed)
	_setup_button(replay_button, REPLAY_TEXT, _on_replay_pressed)
	_setup_button(quit_button, QUIT_TEXT, _on_quit_pressed)
	buttons.add_child(keep_exploring_button)
	buttons.add_child(replay_button)
	buttons.add_child(quit_button)


func _add_stat_row(stats: GridContainer, label_text: String, value_label: Label) -> void:
	var key_label: Label = Label.new()

	key_label.text = label_text
	key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_label.add_theme_font_override(&"font", BODY_FONT)
	key_label.add_theme_font_size_override(&"font_size", 24)
	key_label.add_theme_color_override(&"font_color", STAT_LABEL_COLOR)

	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_override(&"font", BODY_FONT)
	value_label.add_theme_font_size_override(&"font_size", 24)
	value_label.add_theme_color_override(&"font_color", STAT_VALUE_COLOR)

	stats.add_child(key_label)
	stats.add_child(value_label)


func _setup_button(button: Button, text: String, on_press: Callable) -> void:
	var normal: StyleBoxFlat = _button_style(BUTTON_BG, BUTTON_BORDER)
	var hover: StyleBoxFlat = _button_style(BUTTON_HOVER_BG, BUTTON_HOVER_BORDER)

	button.text = text
	button.add_theme_font_override(&"font", BODY_FONT)
	button.add_theme_font_size_override(&"font_size", 22)
	button.add_theme_color_override(&"font_color", TITLE_COLOR)
	button.add_theme_color_override(&"font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", hover)
	button.add_theme_stylebox_override(&"focus", hover)
	button.pressed.connect(on_press)


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale_by: float = screen.y / REFERENCE_HEIGHT
	var unscaled: Vector2 = screen / maxf(scale_by, 0.001)
	var card_size: Vector2

	_root.scale = Vector2(scale_by, scale_by)
	_card.custom_minimum_size.x = CARD_WIDTH
	card_size = _card.get_combined_minimum_size()
	card_size.x = maxf(card_size.x, CARD_WIDTH)
	_card.size = card_size
	_card.position = (unscaled - card_size) * 0.5


static func _panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()

	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 44.0
	style.content_margin_right = 44.0
	style.content_margin_top = 34.0
	style.content_margin_bottom = 34.0

	return style


static func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()

	style.bg_color = fill
	style.border_color = border
	style.border_width_bottom = 2
	style.set_corner_radius_all(6)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0

	return style
