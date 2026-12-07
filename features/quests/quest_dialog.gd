class_name QuestDialog
extends CanvasLayer
## A conversa com quem pede a missão: faixa embaixo da tela com o nome, a fala (falada, quando há
## gravação) e os botões do momento. Oferecendo: Accept / Not now; aceita: a fala de espera com o
## placar; pronta: Hand in, que paga (QuestLog.turn_in). Pausa o jogo e solta o mouse como a loja.

const CLOSE_ACTIONS: Array[StringName] = [&"toggle_menu", &"interact"]
const PANEL_SIZE: Vector2 = Vector2(1100.0, 300.0)
const PANEL_BOTTOM_MARGIN: float = 60.0
const PANEL_COLOR: Color = Color(0.09, 0.07, 0.05, 0.93)
const NAME_GOLD: Color = Color("ffc93c")
const OPEN_SOUND: AudioStream = preload("res://art/audio/ui_open.wav")
const CLOSE_SOUND: AudioStream = preload("res://art/audio/ui_close.wav")
const ACCEPT_SOUND: AudioStream = preload("res://art/audio/ui_equip.wav")
const MAIN_COLORS: PackedColorArray = [Color("e0a92e"), Color("ffc93c"), Color("b8861e")]
const PLAIN_COLORS: PackedColorArray = [Color("3b2a18"), Color("6b4a22"), Color("8a5f2a")]
const PAY_SOUND: AudioStream = preload("res://art/audio/coin.wav")
## O que a fala e os botões são em cada estado da missão.
const LINE_BY_STATE: Dictionary[QuestLog.State, QuestCatalog.Line] = {
	QuestLog.State.OPEN: QuestCatalog.Line.OFFER,
	QuestLog.State.ACTIVE: QuestCatalog.Line.WAITING,
	QuestLog.State.READY: QuestCatalog.Line.DONE,
	QuestLog.State.DONE: QuestCatalog.Line.DONE,
}

var quest_log: QuestLog
var quest: QuestCatalog.Quest

var _panel: PanelContainer = PanelContainer.new()
var _name: Label = InventoryStyle.label("", 34, NAME_GOLD, 900)
var _title: Label = InventoryStyle.label("", 24, Color(InventoryStyle.BEIGE, 0.8), 700)
var _text: Label = InventoryStyle.label("", 28, InventoryStyle.BEIGE, 500)
var _buttons: HBoxContainer = HBoxContainer.new()
var _voice: AudioStreamPlayer = AudioStreamPlayer.new()
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _buttons_by_state: Dictionary[QuestLog.State, Callable] = {
	QuestLog.State.OPEN: _offer_buttons,
	QuestLog.State.ACTIVE: _close_button,
	QuestLog.State.READY: _hand_in_button,
	QuestLog.State.DONE: _close_button,
}


func _ready() -> void:
	var column: VBoxContainer = VBoxContainer.new()

	layer = 21
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_voice.bus = &"Voice" if AudioServer.get_bus_index(&"Voice") >= 0 else &"Master"
	add_child(_voice)
	add_child(_sound)
	_panel.add_theme_stylebox_override(&"panel", InventoryStyle.box(PANEL_COLOR, 18))
	_panel.custom_minimum_size = PANEL_SIZE
	column.add_theme_constant_override(&"separation", 12)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(PANEL_SIZE.x - 60.0, 0.0)
	_buttons.add_theme_constant_override(&"separation", 24)
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(_name)
	column.add_child(_title)
	column.add_child(_text)
	column.add_child(_buttons)
	_panel.add_child(_margin(column))
	add_child(_panel)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return

	for action in CLOSE_ACTIONS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			close()

			return


## Abre a conversa da missão no ponto em que ela está.
func open_for(talked_quest: QuestCatalog.Quest) -> void:
	var state: QuestLog.State = quest_log.state_of(talked_quest)
	var data: Dictionary = QuestCatalog.QUESTS[talked_quest]

	if visible:
		return

	quest = talked_quest
	_name.text = data["giver"]
	_title.text = "%s  ·  %s" % [data["title"], _progress_text(talked_quest)]
	_text.text = data["lines"][LINE_BY_STATE[state]]
	_clear_buttons()
	_buttons_by_state[state].call()
	visible = true
	get_tree().paused = true
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play(OPEN_SOUND)
	_say(QuestCatalog.voice_of(talked_quest, LINE_BY_STATE[state]))


func close() -> void:
	if not visible:
		return

	visible = false
	_voice.stop()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before
	_play(CLOSE_SOUND)


func accept() -> void:
	quest_log.accept(quest)
	_play(ACCEPT_SOUND)
	close()


func hand_in() -> void:
	quest_log.turn_in(quest)
	close()
	_play(PAY_SOUND)


## O texto dos botões à mostra agora (para os testes).
func button_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()

	for button in _buttons.get_children():
		texts.append((button as Button).text)

	return texts


func _progress_text(talked_quest: QuestCatalog.Quest) -> String:
	var data: Dictionary = QuestCatalog.QUESTS[talked_quest]

	return "%d/%d" % [quest_log.progress_of(talked_quest), int(data["count"])]


func _offer_buttons() -> void:
	_add_button("Not now", close)
	_add_button("Accept", accept, true)


func _close_button() -> void:
	_add_button("Close", close)


func _hand_in_button() -> void:
	_add_button("Hand in", hand_in, true)


## O botão do sim (Accept, Hand in) vem em dourado, o resto em madeira.
func _add_button(text: String, action: Callable, is_main: bool = false) -> void:
	var button: Button = Button.new()
	var colors: PackedColorArray = MAIN_COLORS if is_main else PLAIN_COLORS

	button.text = text
	button.custom_minimum_size = Vector2(200.0, 56.0)
	button.add_theme_font_override(&"font", InventoryStyle.font(800))
	button.add_theme_font_size_override(&"font_size", 26)
	button.add_theme_color_override(&"font_color", Color("2a1a08") if is_main else Color.WHITE)
	button.add_theme_color_override(
		&"font_hover_color", Color("2a1a08") if is_main else Color.WHITE
	)
	button.add_theme_stylebox_override(&"normal", InventoryStyle.box(colors[0], 12))
	button.add_theme_stylebox_override(&"hover", InventoryStyle.box(colors[1], 12))
	button.add_theme_stylebox_override(&"pressed", InventoryStyle.box(colors[2], 12))
	button.pressed.connect(action)
	_buttons.add_child(button)


func _clear_buttons() -> void:
	for button in _buttons.get_children():
		_buttons.remove_child(button)
		button.queue_free()


func _margin(content: Control) -> MarginContainer:
	var margin: MarginContainer = MarginContainer.new()

	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)

	margin.add_child(content)

	return margin


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size

	_panel.position = Vector2(
		(screen.x - PANEL_SIZE.x) / 2.0, screen.y - PANEL_SIZE.y - PANEL_BOTTOM_MARGIN
	)


func _say(clip: AudioStream) -> void:
	if clip == null:
		return

	_voice.stream = clip
	_voice.play()


func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()
