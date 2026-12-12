class_name LevelUpNotice
extends CanvasLayer
## A subida de nível sem parar a luta, no jeito da marca de recompensa do Genshin: ao subir, um
## "!" amarelo redondo (com a tecla L no canto; pedido do dono) aparece embaixo das barras, com o
## som do nível, e fica até o jogador olhar. A tecla level_up (L), ou o clique no selo com o mouse
## solto, abre o quadro (faixa dourada "LEVEL UP!", o nível novo e a tabela) com o que ganhou
## desde a última vez (máximos de vida, mana e estamina de antes e de agora, o ganho, moedas);
## abrir apaga o selo. O quadro não pausa: o jogo segue atrás e L ou Esc fecham. Vários níveis de
## uma vez somam num selo só. Os números vêm do
## PlayerCombat e do Vitals; aqui só se lembra os máximos da última olhada para mostrar a
## diferença. Porquês em docs/review/economia_referencias.md.

signal opened

const TOGGLE_ACTION: StringName = &"level_up"
const CLOSE_ACTION: StringName = &"toggle_menu"
const REFERENCE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
## Selo embaixo das barras do canto de cima à esquerda (VitalsHud.CORNER_MARGIN).
const BADGE_RECT: Rect2 = Rect2(48.0, 96.0, 64.0, 64.0)
const BADGE_INK: Color = Color("4a2f0c")
const GAIN_GREEN: Color = Color("8ee07a")
const BAND_HEIGHT: float = 128.0
const POP_SECONDS: float = 0.22
const BADGE_GOLD: Color = Color("e8b64c")
const BADGE_PULSE_SECONDS: float = 0.9
const PANEL_SIZE: Vector2 = Vector2(640.0, 560.0)
const POOL_NAMES: Dictionary[Vitals.Pool, String] = {
	Vitals.Pool.HEALTH: "Max Health",
	Vitals.Pool.MANA: "Max Mana",
	Vitals.Pool.STAMINA: "Max Stamina",
}
## O sino curto avisa no meio da luta; a fanfarra (8 s, art/audio/music) toca só no quadro.
const LEVEL_UP_SOUND: AudioStream = preload("res://art/audio/level_up.wav")
const FANFARE: AudioStream = preload("res://art/audio/music/level_up.ogg")
const FANFARE_VOLUME_DB: float = -6.0

@export var combat: PlayerCombat
@export var vitals: Vitals

## Níveis subidos desde a última vez que o quadro abriu (o selo mostra se for mais que zero).
var pending_levels: int = 0

var _root: Control = Control.new()
var _badge: Button = Button.new()
var _panel: Panel = Panel.new()
var _table: GridContainer = GridContainer.new()
var _reached: Label = Label.new()
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _fanfare: AudioStreamPlayer = AudioStreamPlayer.new()
var _seen_level: int = 1
var _seen_maximums: Dictionary[Vitals.Pool, float] = {}
var _coins_since_seen: int = 0


func _ready() -> void:
	layer = 6
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_sound.stream = LEVEL_UP_SOUND
	add_child(_sound)
	_fanfare.stream = FANFARE
	_fanfare.bus = &"Music"
	_fanfare.volume_db = FANFARE_VOLUME_DB
	_fanfare.finished.connect(_hold_world_music.bind(false))
	add_child(_fanfare)
	_build_badge()
	_build_panel()
	_remember_now()
	combat.leveled_up.connect(_on_leveled_up)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed(TOGGLE_ACTION):
		return

	get_viewport().set_input_as_handled()
	set_open(not is_open())


## Esc fecha o quadro antes do menu de opções ver a tecla.
func _input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed(CLOSE_ACTION):
		get_viewport().set_input_as_handled()
		set_open(false)


## O retângulo do selo numa tela do tamanho dado (a escala segue a altura).
static func badge_rect_for(screen: Vector2) -> Rect2:
	var scale: float = screen.y / REFERENCE_SIZE.y

	return Rect2(BADGE_RECT.position * scale, BADGE_RECT.size * scale)


func is_badge_shown() -> bool:
	return _badge.visible


func is_open() -> bool:
	return _panel.visible


## Abre o quadro com o que ganhou desde a última olhada (e apaga o selo), ou fecha.
func set_open(should_open: bool) -> void:
	if should_open == is_open():
		return

	_panel.visible = should_open
	_hold_world_music(should_open)

	if not should_open:
		_fanfare.stop()

		return

	_fill_table()
	_pop_in()
	_remember_now()
	pending_levels = 0
	_badge.visible = false
	_fanfare.play()
	opened.emit()


## As linhas do quadro: o nível, cada máximo de antes e de agora e as moedas ganhas.
func gained_lines() -> Array[String]:
	var lines: Array[String] = ["Level  %d  →  %d" % [_seen_level, combat.level]]

	for gain in _pool_gains():
		lines.append("%s  %d  →  %d" % gain)

	lines.append("Coins  +%d" % _coins_since_seen)

	return lines


## [nome, antes, agora] de cada máximo.
func _pool_gains() -> Array[Array]:
	var gains: Array[Array] = []

	for pool in POOL_NAMES:
		gains.append([POOL_NAMES[pool], int(_seen_maximums[pool]), int(vitals.maximum(pool))])

	return gains


func _on_leveled_up(new_level: int) -> void:
	pending_levels += 1
	_coins_since_seen += PlayerCombat.coins_for_level(new_level)
	_badge.tooltip_text = "Level Up! x%d" % pending_levels
	_badge.visible = true
	_sound.play()


## A fanfarra toca sozinha: a música do mundo fica parada até ela acabar ou o quadro fechar.
func _hold_world_music(is_held: bool) -> void:
	get_tree().call_group(Soundscape.GROUP, &"hold_music", is_held)


func _remember_now() -> void:
	_seen_level = combat.level
	_coins_since_seen = 0

	for pool in POOL_NAMES:
		_seen_maximums[pool] = vitals.maximum(pool)


func _build_badge() -> void:
	var radius: int = int(BADGE_RECT.size.y * 0.5)
	var style: StyleBoxFlat = InventoryStyle.box(BADGE_GOLD, radius)
	var hover: StyleBoxFlat = InventoryStyle.box(BADGE_GOLD.lightened(0.2), radius)
	var key: Label = InventoryStyle.label(
		InputHints.key_of(TOGGLE_ACTION), 18, InventoryStyle.CREAM, 900
	)
	var key_style: StyleBoxFlat = InventoryStyle.box(BADGE_INK, 9)
	var pulse: Tween

	for box: StyleBoxFlat in [style, hover]:
		box.border_color = Color(1.0, 0.97, 0.85)
		box.set_border_width_all(3)
		box.shadow_color = Color(BADGE_GOLD, 0.6)
		box.shadow_size = 14
	_badge.text = "!"
	_badge.focus_mode = Control.FOCUS_NONE
	_badge.add_theme_font_override(&"font", InventoryStyle.font(900))
	_badge.add_theme_font_size_override(&"font_size", 44)
	_badge.add_theme_color_override(&"font_color", BADGE_INK)
	_badge.add_theme_color_override(&"font_hover_color", BADGE_INK)
	_badge.add_theme_stylebox_override(&"normal", style)
	_badge.add_theme_stylebox_override(&"hover", hover)
	_badge.add_theme_stylebox_override(&"pressed", style)
	_badge.size = BADGE_RECT.size
	_badge.visible = false
	_badge.pressed.connect(set_open.bind(true))
	key_style.border_color = BADGE_GOLD
	key_style.set_border_width_all(2)
	key.add_theme_stylebox_override(&"normal", key_style)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.size = Vector2(26.0, 26.0)
	key.position = BADGE_RECT.size - Vector2(20.0, 20.0)
	_badge.add_child(key)
	add_child(_badge)
	pulse = _badge.create_tween().set_loops()
	pulse.tween_property(_badge, "modulate", Color(1.25, 1.2, 0.95), BADGE_PULSE_SECONDS)
	pulse.tween_property(_badge, "modulate", Color.WHITE, BADGE_PULSE_SECONDS)


func _build_panel() -> void:
	var style: StyleBoxFlat = InventoryStyle.box(Color(0.06, 0.07, 0.11, 0.96), 22)
	var band: Panel = Panel.new()
	var band_style: StyleBoxFlat = InventoryStyle.box(BADGE_GOLD, 0)
	var title: Label = InventoryStyle.label("LEVEL UP!", 68, BADGE_INK, 900)
	var hint_text: String = "%s or Esc to close" % InputHints.key_of(TOGGLE_ACTION)
	var hint: Label = InventoryStyle.label(hint_text, 22, Color(InventoryStyle.BEIGE, 0.7))
	var rule: ColorRect = ColorRect.new()

	style.border_color = BADGE_GOLD
	style.set_border_width_all(3)
	style.shadow_color = Color(BADGE_GOLD, 0.3)
	style.shadow_size = 28
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.position = (REFERENCE_SIZE - PANEL_SIZE) * 0.5
	_panel.size = PANEL_SIZE
	_panel.pivot_offset = PANEL_SIZE * 0.5
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	_root.add_child(_panel)
	band_style.corner_radius_top_left = 20
	band_style.corner_radius_top_right = 20
	band_style.border_color = BADGE_GOLD.darkened(0.35)
	band_style.border_width_bottom = 4
	band.add_theme_stylebox_override(&"panel", band_style)
	band.position = Vector2(3.0, 3.0)
	band.size = Vector2(PANEL_SIZE.x - 6.0, BAND_HEIGHT)
	_panel.add_child(band)
	_add_centered(title, 22.0, 90.0)
	_reached.add_theme_font_override(&"font", InventoryStyle.font(900))
	_reached.add_theme_font_size_override(&"font_size", 40)
	_reached.add_theme_color_override(&"font_color", InventoryStyle.CREAM)
	_add_centered(_reached, BAND_HEIGHT + 22.0, 52.0)
	rule.color = Color(BADGE_GOLD, 0.5)
	rule.position = Vector2(80.0, BAND_HEIGHT + 88.0)
	rule.size = Vector2(PANEL_SIZE.x - 160.0, 2.0)
	_panel.add_child(rule)
	_table.columns = 3
	_table.position = Vector2(90.0, BAND_HEIGHT + 112.0)
	_table.size = Vector2(PANEL_SIZE.x - 180.0, 220.0)
	_table.add_theme_constant_override(&"h_separation", 28)
	_table.add_theme_constant_override(&"v_separation", 16)
	_panel.add_child(_table)
	_add_centered(hint, PANEL_SIZE.y - 56.0, 32.0)


func _add_centered(line: Label, top: float, height: float) -> void:
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.position = Vector2(0.0, top)
	line.size = Vector2(PANEL_SIZE.x, height)
	_panel.add_child(line)


## A tabela do quadro: cada máximo de antes → agora com o ganho em verde, e as moedas em ouro.
func _fill_table() -> void:
	for cell in _table.get_children():
		cell.queue_free()

	_reached.text = "Level %d" % combat.level

	for gain in _pool_gains():
		_add_row(gain[0], "%d  →  %d" % [gain[1], gain[2]], "+%d" % (gain[2] - gain[1]), GAIN_GREEN)

	_add_row("Coins", "", "+%d" % _coins_since_seen, BADGE_GOLD)


func _add_row(name_text: String, change: String, gain: String, gain_color: Color) -> void:
	var cells: Array[Label] = [
		InventoryStyle.label(name_text, 28, InventoryStyle.BEIGE, 700),
		InventoryStyle.label(change, 28, InventoryStyle.CREAM, 800),
		InventoryStyle.label(gain, 28, gain_color, 900),
	]

	cells[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cells[1].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cells[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cells[2].custom_minimum_size.x = 70.0

	for cell in cells:
		_table.add_child(cell)


## O quadro entra crescendo de leve e acendendo.
func _pop_in() -> void:
	var pop: Tween = _panel.create_tween().set_parallel().set_trans(Tween.TRANS_BACK)

	_panel.scale = Vector2(0.85, 0.85)
	_panel.modulate.a = 0.0
	pop.tween_property(_panel, "scale", Vector2.ONE, POP_SECONDS).set_ease(Tween.EASE_OUT)
	pop.tween_property(_panel, "modulate:a", 1.0, POP_SECONDS * 0.6)


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = screen.y / REFERENCE_SIZE.y

	_root.scale = Vector2(scale, scale)
	_root.position = Vector2((screen.x - REFERENCE_SIZE.x * scale) * 0.5, 0.0)
	_badge.scale = Vector2(scale, scale)
	_badge.position = badge_rect_for(screen).position
