class_name LevelUpNotice
extends CanvasLayer
## A subida de nível sem parar a luta, no jeito da marca de recompensa do Genshin: ao subir, um
## "!" amarelo redondo (com a tecla L no canto; pedido do dono) aparece embaixo das barras, com o
## som do nível, e fica até o jogador olhar. A tecla level_up (L), ou o clique no selo com o mouse
## solto, abre o quadro (faixa dourada, o nível novo, os atributos e as moedas ganhas desde a última
## olhada) e apaga o selo. O quadro não pausa: o jogo segue atrás e L ou Esc fecham. Vários níveis
## de uma vez somam num selo só. Porquês em docs/review/economia_referencias.md.
##
## The panel's body is LevelPointRows: the player plans where each point goes (keys 1 to 5 or
## the + buttons, Shift or − takes one back), and only Enter or Confirm spends them; Backspace
## undoes the plan and closing gives the planned points back. While it is open the mouse is free
## for the buttons (as in the inventory) and comes back captured on closing.
##
## The moment itself is marked too: a gold glow rises on the hero (LevelUpGlow) and a banner shows
## the new level and goes by itself. The panel wears the inventory's look: the two read as one game.

signal opened

const TOGGLE_ACTION: StringName = &"level_up"
const CLOSE_ACTION: StringName = &"toggle_menu"
const REFERENCE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
## Selo embaixo das barras do canto de cima à esquerda (VitalsHud.CORNER_MARGIN) e do número
## do XP, com folga para o brilho dele.
const BADGE_RECT: Rect2 = Rect2(48.0, 122.0, 64.0, 64.0)
const BADGE_INK: Color = Color("4a2f0c")
const POP_SECONDS: float = 0.22
const BADGE_GOLD: Color = Color("e8b64c")
const BADGE_PULSE_SECONDS: float = 0.9
const PANEL_SIZE: Vector2 = Vector2(920.0, 640.0)
## The panel's parts, top to bottom, like the inventory's item panel (InventoryDetail).
const PANEL_HEADER_HEIGHT: float = 72.0
const PANEL_ART_HEIGHT: float = 150.0
const PANEL_FOOTER_HEIGHT: float = 64.0
const PANEL_SIDE: float = 60.0
const PANEL_RARITY: int = 5
const ROW_HEIGHT: float = 56.0
const CHANGE_COLUMN_WIDTH: float = 240.0
const GAIN_COLUMN_WIDTH: float = 110.0
const ROW_LINE: Color = Color(0.29, 0.33, 0.4, 0.15)
const PANEL_FOOTER: Color = Color("e0d7c5")
## Gains on the cream body: darker than the green and gold used over the dark world.
const COINS_ON_CREAM: Color = Color("8a5a10")
const FOOTER_INK: Color = Color("2f3644")
## The world behind the open panel goes this dark; a gold frame this far outside the panel.
const PANEL_DIM_ALPHA: float = 0.5
const PANEL_FRAME_GAP: float = 6.0
const PANEL_FRAME_WIDTH: int = 3
## While the panel is open these keys plan a point on an attribute (with Shift: take one back).
const POINT_KEYS: Dictionary[Key, HeroAttributes.Stat] = {
	KEY_1: HeroAttributes.Stat.HEALTH,
	KEY_2: HeroAttributes.Stat.MANA,
	KEY_3: HeroAttributes.Stat.STAMINA,
	KEY_4: HeroAttributes.Stat.STRENGTH,
	KEY_5: HeroAttributes.Stat.INTELLIGENCE,
}
const POINTS_TEXT: String = "%d to spend:"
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
var _badge_pulse: Tween
var _panel: Panel = Panel.new()
var _table: GridContainer = GridContainer.new()
var _rows: LevelPointRows = LevelPointRows.new()
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _reached: Label = InventoryStyle.label("", 64, Color.WHITE, 900)
var _climb: Label = InventoryStyle.label("", 26, Color(1.0, 1.0, 1.0, 0.92), 800)
var _next: Label = InventoryStyle.label("", 22, Color(1.0, 1.0, 1.0, 0.85), 700)
var _banner: LevelUpBanner = LevelUpBanner.new()
var _dim: ColorRect = ColorRect.new()
## Catches the clicks on the whole window while open (the _dim is scaled with _root and leaves
## side bands on a wide window).
var _blocker: ColorRect = ColorRect.new()
var _footer: Panel
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _fanfare: AudioStreamPlayer = AudioStreamPlayer.new()
var _seen_level: int = 1
var _coins_since_seen: int = 0


func _ready() -> void:
	layer = 6
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.color = Color.TRANSPARENT
	_blocker.visible = false
	add_child(_blocker)
	add_child(_root)
	add_to_group(AdminPanel.MOUSE_GROUP)
	_sound.stream = LEVEL_UP_SOUND
	_sound.bus = &"Effects"
	add_child(_sound)
	_fanfare.stream = FANFARE
	_fanfare.bus = &"Music"
	_fanfare.volume_db = FANFARE_VOLUME_DB
	_fanfare.finished.connect(_hold_world_music.bind(false))
	add_child(_fanfare)
	_build_badge()
	_root.add_child(_banner)
	_build_panel()
	forget_levels()
	combat.leveled_up.connect(_on_leveled_up)
	combat.points_changed.connect(_on_points_changed)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_warm_glow.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed(TOGGLE_ACTION):
		return
	if not is_open() and not _can_open():
		return
	get_viewport().set_input_as_handled()
	set_open(not is_open())


func _can_open() -> bool:
	if get_tree().paused or AdminPanel.others_hold_mouse(self):
		return false
	return combat == null or combat.player == null or combat.player.is_input_enabled


## Esc fecha o quadro antes do menu de opções ver a tecla.
func _input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed(CLOSE_ACTION):
		get_viewport().set_input_as_handled()
		set_open(false)

		return

	var key: InputEventKey = event as InputEventKey

	# Only with points to put: without them 1 stays the weapon key.
	if is_open() and key != null and key.pressed and not key.echo and combat.unspent_points > 0:
		_take_key(key)


## 1 to 5 plan a point (Shift + the key takes one back), Enter spends the plan, Backspace undoes it.
func _take_key(key: InputEventKey) -> void:
	# A number being typed in the admin panel is not a key of this one.
	var code: Key = KEY_NONE if NumberField.is_typing(self) else key.physical_keycode
	var plan_keys: Dictionary[Key, Callable] = {
		KEY_ENTER: _rows.confirm, KEY_KP_ENTER: _rows.confirm, KEY_BACKSPACE: _rows.undo
	}

	if POINT_KEYS.has(code):
		(_rows.remove if key.shift_pressed else _rows.add).call(POINT_KEYS[code])
	elif plan_keys.has(code):
		plan_keys[code].call()
	else:
		return

	get_viewport().set_input_as_handled()


## The panel's attribute rows (the plan of the points), for the tests.
func point_rows() -> LevelPointRows:
	return _rows

## O retângulo do selo numa tela do tamanho dado (a escala segue a altura).
static func badge_rect_for(screen: Vector2) -> Rect2:
	var scale: float = screen.y / REFERENCE_SIZE.y
	return Rect2(BADGE_RECT.position * scale, BADGE_RECT.size * scale)

func is_badge_shown() -> bool:
	return _badge.visible

func is_open() -> bool:
	return _panel.visible

func is_banner_shown() -> bool:
	return _banner.visible

## The panel's line with the XP still needed ("Next level  30 / 200 XP").
func next_level_text() -> String:
	return _next.text

## Under the big level line: empty for one level, "3 levels at once" for more.
func climb_text() -> String:
	var climbed: int = combat.level - _seen_level
	return "" if climbed <= 1 else "%d levels at once" % climbed

## The banner's big line ("Level 2").
func banner_text() -> String:
	return _banner.level_text()


## Abre o quadro com o que ganhou desde a última olhada (e apaga o selo), ou fecha.
func set_open(should_open: bool) -> void:
	if should_open == is_open():
		return

	_panel.visible = should_open
	_dim.visible = should_open
	_blocker.visible = should_open
	_hold_world_music(should_open)
	_banner.cancel()

	if not should_open:
		_fanfare.stop()
		# Closing without Confirm gives the planned points back.
		_rows.undo()
		# Only if nothing took the mouse since (a click, another screen on top).
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not AdminPanel.others_hold_mouse(self):
			Input.mouse_mode = _mouse_mode_before
		forget_levels()

		return

	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fill_table()
	_pop_in()
	pending_levels = 0
	_badge.visible = false
	_fanfare.play()
	opened.emit()


## The panel's summary since the last look: the level and the coins earned.
func gained_lines() -> Array[String]:
	return ["Level  %d  →  %d" % [_seen_level, combat.level], "Coins  +%d" % _coins_since_seen]


func _on_leveled_up(new_level: int) -> void:
	pending_levels += 1
	_coins_since_seen += PlayerCombat.coins_for_level(new_level)
	_badge.tooltip_text = "Level Up! x%d" % pending_levels
	_badge.visible = true
	_sound.play()
	_banner.show_level(new_level)

	if combat.player != null:
		LevelUpGlow.play_on(combat.player)


func _warm_glow() -> void:
	if is_instance_valid(combat) and is_instance_valid(combat.player):
		LevelUpGlow.warm(combat.player)


## A fanfarra toca sozinha: a música do mundo fica parada até ela acabar ou o quadro fechar.
func _hold_world_music(is_held: bool) -> void:
	get_tree().call_group(Soundscape.GROUP, &"hold_music", is_held)


## What was seen counts from here (panel closed, or hero set by the admin); a point to put stays.
func forget_levels() -> void:
	_seen_level = combat.level
	_coins_since_seen = 0
	pending_levels = 0
	_banner.cancel()
	_badge.visible = combat.unspent_points > 0
	if combat.unspent_points > 0:
		var unit: String = "point" if combat.unspent_points == 1 else "points"
		_badge.tooltip_text = "%d unspent %s" % [combat.unspent_points, unit]


func _build_badge() -> void:
	var radius: int = int(BADGE_RECT.size.y * 0.5)
	var style: StyleBoxFlat = InventoryStyle.box(BADGE_GOLD, radius)
	var hover: StyleBoxFlat = InventoryStyle.box(BADGE_GOLD.lightened(0.2), radius)
	var key: Label = InventoryStyle.label(
		InputHints.key_of(TOGGLE_ACTION), 22, InventoryStyle.CREAM, 900
	)
	var key_style: StyleBoxFlat = InventoryStyle.box(BADGE_INK, 9)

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
	key.size = Vector2(32.0, 32.0)
	key.position = BADGE_RECT.size - Vector2(24.0, 24.0)
	_badge.add_child(key)
	add_child(_badge)
	_badge_pulse = _badge.create_tween().set_loops()
	_badge_pulse.tween_property(_badge, "modulate", Color(1.25, 1.2, 0.95), BADGE_PULSE_SECONDS)
	_badge_pulse.tween_property(_badge, "modulate", Color.WHITE, BADGE_PULSE_SECONDS)
	_badge_pulse.pause()
	_badge.visibility_changed.connect(_sync_badge_pulse)


func _sync_badge_pulse() -> void:
	if _badge.visible:
		_badge_pulse.play()
		return
	_badge_pulse.pause()
	_badge.modulate = Color.WHITE


## The panel in the inventory's look: name band, gradient with the new level, cream body with
## the table, and a footer with the keys.
func _build_panel() -> void:
	var style: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM, 6)
	var header: Panel = Panel.new()
	var art: TextureRect = TextureRect.new()
	var title: Label = InventoryStyle.label("Level Up!", 38, Color.WHITE, 800)
	var frame: Panel = Panel.new()
	var frame_style: StyleBoxFlat = InventoryStyle.box(Color.TRANSPARENT, 10)
	var body_top: float = PANEL_HEADER_HEIGHT + PANEL_ART_HEIGHT

	_dim.color = Color(0.0, 0.0, 0.0, PANEL_DIM_ALPHA)
	_dim.size = REFERENCE_SIZE
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.visible = false
	_root.add_child(_dim)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 24
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.position = (REFERENCE_SIZE - PANEL_SIZE) * 0.5
	_panel.size = PANEL_SIZE
	_panel.pivot_offset = PANEL_SIZE * 0.5
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	_root.add_child(_panel)
	frame_style.border_color = BADGE_GOLD
	frame_style.set_border_width_all(PANEL_FRAME_WIDTH)
	frame.add_theme_stylebox_override(&"panel", frame_style)
	frame.position = -Vector2.ONE * PANEL_FRAME_GAP
	frame.size = PANEL_SIZE + Vector2.ONE * PANEL_FRAME_GAP * 2.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(frame)
	header.add_theme_stylebox_override(
		&"panel", InventoryStyle.box(InventoryStyle.HEADER_BY_RARITY[PANEL_RARITY], 0)
	)
	header.size = Vector2(PANEL_SIZE.x, PANEL_HEADER_HEIGHT)
	_panel.add_child(header)
	title.position = Vector2(PANEL_SIDE * 0.75, 10.0)
	header.add_child(title)
	art.texture = InventoryStyle.gradient(PANEL_RARITY)
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.position = Vector2(0.0, PANEL_HEADER_HEIGHT)
	art.size = Vector2(PANEL_SIZE.x, PANEL_ART_HEIGHT)
	_panel.add_child(art)
	_reached.position = Vector2(PANEL_SIDE * 0.75, 18.0)
	_reached.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.3))
	_reached.add_theme_constant_override(&"outline_size", 8)
	art.add_child(_reached)
	_climb.position = Vector2(PANEL_SIDE * 0.75, 98.0)
	_climb.size.y = 36.0
	_climb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	art.add_child(_climb)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next.position = Vector2(PANEL_SIZE.x * 0.5, 98.0)
	_next.size = Vector2(PANEL_SIZE.x * 0.5 - PANEL_SIDE * 0.75, 36.0)
	art.add_child(_next)
	_rows.setup(combat, vitals)
	_rows.position = Vector2(PANEL_SIDE, body_top + 10.0)
	_rows.plan_changed.connect(_fill_footer)
	_panel.add_child(_rows)
	_table.columns = 3
	_table.position = Vector2(
		PANEL_SIDE, body_top + 10.0 + LevelPointRows.ROW_HEIGHT * HeroAttributes.Stat.size()
	)
	_table.size = Vector2(PANEL_SIZE.x - PANEL_SIDE * 2.0, ROW_HEIGHT)
	_table.add_theme_constant_override(&"h_separation", 0)
	_table.add_theme_constant_override(&"v_separation", 0)
	_panel.add_child(_table)
	_footer = Panel.new()
	_footer.add_theme_stylebox_override(&"panel", InventoryStyle.box(PANEL_FOOTER, 0))
	_footer.position = Vector2(0.0, PANEL_SIZE.y - PANEL_FOOTER_HEIGHT)
	_footer.size = Vector2(PANEL_SIZE.x, PANEL_FOOTER_HEIGHT)
	_panel.add_child(_footer)


## The panel's body: the attribute rows (LevelPointRows) and, under them, the coins in gold.
func _fill_table() -> void:
	for cell in _table.get_children():
		cell.queue_free()

	_reached.text = "Level %d" % combat.level
	# The big line already says the level; this one only speaks up for several at once.
	_climb.text = climb_text()
	_next.text = VitalsHud.xp_line(combat, "Next level  ")
	_rows.refresh()
	_add_row("Coins", "", "+%d" % _coins_since_seen, COINS_ON_CREAM)
	_fill_footer()


## The footer: with points to put, how many are left, the keys and the Confirm and Undo buttons;
## then how to close.
func _fill_footer() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var close: HBoxContainer = InventoryStyle.key_hint(
		[InputHints.key_of(TOGGLE_ACTION), "Esc"], "Close", 18, FOOTER_INK
	)

	for old in _footer.get_children():
		_footer.remove_child(old)
		old.queue_free()

	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 14)
	row.size = _footer.size
	_footer.add_child(row)

	if combat.unspent_points > 0:
		row.add_child(
			InventoryStyle.label(POINTS_TEXT % _rows.points_left(), 20, COINS_ON_CREAM, 900)
		)
		row.add_child(InventoryStyle.key_hint(["1-5"], "Add", 18, FOOTER_INK))
		row.add_child(InventoryStyle.key_hint(["Shift"], "Remove", 18, FOOTER_INK))
		for button: Button in [
			LevelPointRows.plan_button("Undo", _rows.undo),
			LevelPointRows.plan_button("Confirm (Enter)", _rows.confirm),
		]:
			button.disabled = _rows.planned_total() <= 0
			row.add_child(button)

	row.add_child(close)


## The text of the footer, for the tests ("1 to spend: 1 Health 2 Mana 3 Stamina ...").
func footer_text() -> String:
	var words: PackedStringArray = []
	for label: Label in _footer.find_children("*", "Label", true, false):
		words.append(label.text)
	return " ".join(words)


func _on_points_changed() -> void:
	if is_open():
		_fill_table()


func _add_row(name_text: String, change: String, gain: String, gain_color: Color) -> void:
	var cells: Array[Label] = [
		InventoryStyle.label(name_text, 28, InventoryStyle.CREAM_TEXT, 700),
		InventoryStyle.label(change, 28, InventoryStyle.CREAM_TEXT, 800),
		InventoryStyle.label(gain, 28, gain_color, 900),
	]
	cells[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cells[1].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cells[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cells[1].custom_minimum_size.x = CHANGE_COLUMN_WIDTH
	cells[2].custom_minimum_size.x = GAIN_COLUMN_WIDTH
	for cell in cells:
		cell.custom_minimum_size.y = ROW_HEIGHT
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_theme_stylebox_override(&"normal", _row_line())
		_table.add_child(cell)


## The thin line under each row of the table.
static func _row_line() -> StyleBoxFlat:
	var line: StyleBoxFlat = StyleBoxFlat.new()
	line.bg_color = Color.TRANSPARENT
	line.border_color = ROW_LINE
	line.border_width_bottom = 2
	return line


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
