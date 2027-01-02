class_name SettingsMenu
extends CanvasLayer
## Menu do Esc: abas de tela, gráficos, áudio e controles montadas a partir do GameSettings,
## atalho para a demo do Forsworn Keep, voltar ao jogo e sair.
## Esc abre e fecha; quem joga escuta visibility_changed para travar e soltar o personagem.

signal keep_shortcut_pressed

const ROW_FONT_SIZE: int = 20
const OPTION_MIN_WIDTH: float = 300.0
const SLIDER_VALUE_WIDTH: float = 64.0
const PANEL_MAX_HEIGHT_SHARE: float = 0.86
const PANEL_MAX_WIDTH_SHARE: float = 0.92
const PANEL_PREFERRED_SIZE: Vector2 = Vector2(720.0, 680.0)
const PERCENT_FORMAT: String = "%d%%"
const JUMP_KEEP_TEXT: String = "Jump to Forsworn Keep"
const RESTART_KEEP_TEXT: String = "Restart Forsworn Keep"
const BOOT_SCENE_PATH: String = "res://features/boot/boot.tscn"
const OPEN_SOUND: AudioStream = preload("res://art/audio/ui_open.wav")
const CLOSE_SOUND: AudioStream = preload("res://art/audio/ui_close.wav")
const CLICK_SOUND: AudioStream = preload("res://art/audio/ui_click.wav")

var _options_by_setting: Dictionary[GameSettings.Setting, OptionButton] = {}
var _sliders_by_setting: Dictionary[GameSettings.Setting, HSlider] = {}

@onready var _panel: PanelContainer = $Panel
@onready var _display_rows: GridContainer = %DisplayRows
@onready var _graphics_rows: GridContainer = %GraphicsRows
@onready var _audio_rows: GridContainer = %AudioRows
@onready var _controls_rows: GridContainer = %ControlsRows
@onready var _keep_button: Button = %KeepButton
@onready var _resume_button: Button = %ResumeButton
@onready var _restore_world_button: Button = %RestoreWorldButton
@onready var _admin_button: Button = %AdminButton
@onready var _quit_button: Button = %QuitButton
@onready var _interface_sound: AudioStreamPlayer = %InterfaceSound


func _ready() -> void:
	var rows_by_section: Dictionary[GameSettings.Section, GridContainer] = {
		GameSettings.Section.DISPLAY: _display_rows,
		GameSettings.Section.GRAPHICS: _graphics_rows,
		GameSettings.Section.AUDIO: _audio_rows,
		GameSettings.Section.CONTROLS: _controls_rows,
	}

	hide()
	add_to_group(AdminPanel.MOUSE_GROUP)
	visibility_changed.connect(_on_visibility_changed)
	_keep_button.pressed.connect(_on_keep_pressed)
	_resume_button.pressed.connect(_on_resume_pressed)
	_restore_world_button.pressed.connect(_on_restore_world_pressed)
	_admin_button.pressed.connect(_on_admin_pressed)
	_admin_button.visible = OS.is_debug_build()
	_quit_button.pressed.connect(GameExit.quit)

	for section in rows_by_section:
		_add_rows(rows_by_section[section], GameSettings.settings_in(section))

	_refresh_keep_button()
	get_viewport().size_changed.connect(_fit)
	_fit()


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"toggle_menu"):
		return

	visible = not visible
	get_viewport().set_input_as_handled()
	_play_interface_sound(OPEN_SOUND if visible else CLOSE_SOUND)

	if not visible:
		return

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fit()
	_show_chosen_options()


## As opções salvas são carregadas depois que o menu é montado: o menu confere ao abrir.
func _show_chosen_options() -> void:
	for setting in _options_by_setting:
		var options: OptionButton = _options_by_setting[setting]

		options.select(GameSettings.chosen_option(setting))

	for setting in _sliders_by_setting:
		var slider: HSlider = _sliders_by_setting[setting]

		slider.set_value_no_signal(GameSettings.chosen_option(setting))
		_show_slider_value(slider)

	_refresh_keep_button()


func _refresh_keep_button() -> void:
	var scene: Node = get_tree().current_scene

	_keep_button.disabled = (
		scene != null
		and scene.has_method(&"can_restart_keep_demo")
		and not scene.call(&"can_restart_keep_demo")
	)
	_keep_button.text = RESTART_KEEP_TEXT if KeepVisit.is_demo_mode else JUMP_KEEP_TEXT


func _add_rows(rows: GridContainer, settings: Array[GameSettings.Setting]) -> void:
	for setting in settings:
		var label: Label = Label.new()
		var control: Control = (
			_make_slider(setting) if GameSettings.is_slider(setting) else _make_options(setting)
		)

		rows.add_child(label)
		rows.add_child(control)
		label.text = GameSettings.LABEL_BY_SETTING[setting]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override(&"font_size", ROW_FONT_SIZE)
		control.custom_minimum_size.x = OPTION_MIN_WIDTH


func _make_options(setting: GameSettings.Setting) -> OptionButton:
	var options: OptionButton = OptionButton.new()

	options.add_theme_font_size_override(&"font_size", ROW_FONT_SIZE)

	for option_label in GameSettings.option_labels_of(setting):
		options.add_item(option_label)

	options.item_selected.connect(
		func(option: int) -> void:
			GameSettings.choose(setting, option)
			_play_interface_sound(CLICK_SOUND)
	)
	_options_by_setting[setting] = options

	return options


## Slider com o valor ao lado; aplica enquanto arrasta, o clique soa só ao soltar.
func _make_slider(setting: GameSettings.Setting) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var slider: HSlider = HSlider.new()
	var value_label: Label = Label.new()
	var valid_range: Vector2i = GameSettings.option_range(setting)

	slider.min_value = valid_range.x
	slider.max_value = valid_range.y
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value_label.custom_minimum_size.x = SLIDER_VALUE_WIDTH
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override(&"font_size", ROW_FONT_SIZE)
	row.add_child(slider)
	row.add_child(value_label)

	slider.value_changed.connect(
		func(value: float) -> void:
			GameSettings.choose(setting, int(value), false)
			_show_slider_value(slider)
	)
	slider.drag_ended.connect(
		func(_changed: bool) -> void:
			GameSettings.flush_save()
			_play_interface_sound(CLICK_SOUND)
	)
	_sliders_by_setting[setting] = slider

	return row


func _show_slider_value(slider: HSlider) -> void:
	var value_label: Label = slider.get_parent().get_child(1) as Label

	value_label.text = PERCENT_FORMAT % int(slider.value)


func _on_visibility_changed() -> void:
	if visible:
		_fit()
		return

	GameSettings.flush_save()


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var min_width: float = _panel.get_combined_minimum_size().x
	var width: float = minf(
		maxf(PANEL_PREFERRED_SIZE.x, min_width), screen.x * PANEL_MAX_WIDTH_SHARE
	)
	var height: float = minf(PANEL_PREFERRED_SIZE.y, screen.y * PANEL_MAX_HEIGHT_SHARE)
	var half: Vector2 = Vector2(width, height) * 0.5

	_panel.offset_left = -half.x
	_panel.offset_right = half.x
	_panel.offset_top = -half.y
	_panel.offset_bottom = half.y


func _play_interface_sound(sound: AudioStream) -> void:
	_interface_sound.stream = sound
	_interface_sound.play()


func _on_resume_pressed() -> void:
	_play_interface_sound(CLOSE_SOUND)
	hide()


func _on_restore_world_pressed() -> void:
	_play_interface_sound(CLICK_SOUND)
	Destruction.restore_world(get_tree())
	hide()


func _on_keep_pressed() -> void:
	var current_scene: Node = get_tree().current_scene

	_play_interface_sound(CLICK_SOUND)
	keep_shortcut_pressed.emit()
	hide()

	if current_scene != null and KeepVisit.is_demo_mode:
		if current_scene.has_method(&"restart_keep_demo"):
			current_scene.call(&"restart_keep_demo")
			return

	if current_scene != null and current_scene.has_method(&"jump_to_keep_demo"):
		current_scene.call(&"jump_to_keep_demo")
		return

	if current_scene != null and current_scene.get_node_or_null(^"OpenWorld") != null:
		KeepVisit.request_demo()
		Boot.next_world_scene = Boot.WILDS
		get_tree().change_scene_to_file(BOOT_SCENE_PATH)


## O menu fecha antes: ao fechar ele prende o mouse, e o painel o solta de novo.
func _on_admin_pressed() -> void:
	_play_interface_sound(CLICK_SOUND)
	get_tree().call_group(AdminPanel.GROUP, &"set_open", false)
	hide()
	get_tree().call_group(AdminPanel.GROUP, &"set_open", true)
