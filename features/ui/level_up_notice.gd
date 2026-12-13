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
##
## The moment itself is marked too: a gold glow rises on the hero (LevelUpGlow) and a banner with
## the new level shows at the top of the screen and goes by itself. The panel wears the
## inventory's look (coloured name band, gradient, cream body), so the two read as one game.

signal opened

const TOGGLE_ACTION: StringName = &"level_up"
const CLOSE_ACTION: StringName = &"toggle_menu"
const REFERENCE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
## Selo embaixo das barras do canto de cima à esquerda (VitalsHud.CORNER_MARGIN).
const BADGE_RECT: Rect2 = Rect2(48.0, 96.0, 64.0, 64.0)
const BADGE_INK: Color = Color("4a2f0c")
const POP_SECONDS: float = 0.22
const BADGE_GOLD: Color = Color("e8b64c")
const BADGE_PULSE_SECONDS: float = 0.9
const PANEL_SIZE: Vector2 = Vector2(680.0, 540.0)
## The panel's parts, top to bottom, like the inventory's item panel (InventoryDetail).
const PANEL_HEADER_HEIGHT: float = 72.0
const PANEL_ART_HEIGHT: float = 150.0
const PANEL_FOOTER_HEIGHT: float = 64.0
const PANEL_SIDE: float = 40.0
const PANEL_RARITY: int = 5
const ROW_HEIGHT: float = 56.0
const CHANGE_COLUMN_WIDTH: float = 240.0
const GAIN_COLUMN_WIDTH: float = 110.0
const ROW_LINE: Color = Color(0.29, 0.33, 0.4, 0.15)
const PANEL_FOOTER: Color = Color("e0d7c5")
## Gains on the cream body: darker than the green and gold used over the dark world.
const GAIN_ON_CREAM: Color = Color("2f8a3f")
const COINS_ON_CREAM: Color = Color("8a5a10")
const FOOTER_INK: Color = Color("2f3644")
## The world behind the open panel goes this dark; a gold frame this far outside the panel.
const PANEL_DIM_ALPHA: float = 0.5
const PANEL_FRAME_GAP: float = 6.0
const PANEL_FRAME_WIDTH: int = 3
## The banner at the top of the screen: where, how big, and how long it shows.
const BANNER_TOP: float = 150.0
const BANNER_SIZE: Vector2 = Vector2(900.0, 210.0)
const BANNER_IN_SECONDS: float = 0.3
const BANNER_HOLD_SECONDS: float = 2.6
const BANNER_OUT_SECONDS: float = 0.7
const BANNER_START_SCALE: float = 0.88
const BANNER_SHADE_ALPHA: float = 0.28
## Sizes of the banner's lines at 1080p: the event's name first, the level under it, the key last
## (Claude's numbers, the owner did not pick them).
const BANNER_TITLE_SIZE: int = 66
const BANNER_LEVEL_SIZE: int = 40
const BANNER_HINT_SIZE: int = 26
const BANNER_RULE_WIDTH: float = 170.0
const BANNER_RULE_GAP: float = 255.0
const BANNER_OUTLINE: Color = Color(0.1, 0.07, 0.03, 0.85)
## While the panel is open these keys put a level point on a pool (PlayerCombat.spend_point).
const POINT_KEYS: Dictionary[Key, Vitals.Pool] = {
	KEY_1: Vitals.Pool.HEALTH, KEY_2: Vitals.Pool.MANA, KEY_3: Vitals.Pool.STAMINA
}
const POINTS_TEXT: String = "%d to spend:"
const SHORT_POOL_NAMES: Dictionary[Vitals.Pool, String] = {
	Vitals.Pool.HEALTH: "Health", Vitals.Pool.MANA: "Mana", Vitals.Pool.STAMINA: "Stamina"
}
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
var _reached: Label = InventoryStyle.label("", 64, Color.WHITE, 900)
var _climb: Label = InventoryStyle.label("", 26, Color(1.0, 1.0, 1.0, 0.92), 800)
var _next: Label = InventoryStyle.label("", 22, Color(1.0, 1.0, 1.0, 0.85), 700)
var _banner: Control = Control.new()
var _banner_level: Label = InventoryStyle.label("", BANNER_LEVEL_SIZE, InventoryStyle.CREAM, 900)
var _dim: ColorRect = ColorRect.new()
var _footer: Panel = Panel.new()
var _banner_fade: Tween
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
	_build_banner()
	_build_panel()
	_remember_now()
	combat.leveled_up.connect(_on_leveled_up)
	combat.points_changed.connect(_on_points_changed)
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

		return

	var key: InputEventKey = event as InputEventKey

	# 1, 2 and 3 put a point on health, mana or stamina while there is one to put.
	if is_open() and key != null and key.pressed and not key.echo:
		if POINT_KEYS.has(key.physical_keycode) and combat.unspent_points > 0:
			get_viewport().set_input_as_handled()
			combat.spend_point(POINT_KEYS[key.physical_keycode])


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
	return _banner_level.text


## Abre o quadro com o que ganhou desde a última olhada (e apaga o selo), ou fecha.
func set_open(should_open: bool) -> void:
	if should_open == is_open():
		return

	_panel.visible = should_open
	_dim.visible = should_open
	_hold_world_music(should_open)
	_banner.visible = false

	if not should_open:
		_fanfare.stop()
		# What was seen counts from here; a point still to put keeps the badge up.
		_remember_now()
		_badge.visible = combat.unspent_points > 0

		return

	_fill_table()
	_pop_in()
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
	_show_banner(new_level)

	if combat.player != null:
		LevelUpGlow.play_on(combat.player)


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
		InputHints.key_of(TOGGLE_ACTION), 22, InventoryStyle.CREAM, 900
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
	key.size = Vector2(32.0, 32.0)
	key.position = BADGE_RECT.size - Vector2(24.0, 24.0)
	_badge.add_child(key)
	add_child(_badge)
	pulse = _badge.create_tween().set_loops()
	pulse.tween_property(_badge, "modulate", Color(1.25, 1.2, 0.95), BADGE_PULSE_SECONDS)
	pulse.tween_property(_badge, "modulate", Color.WHITE, BADGE_PULSE_SECONDS)


## The panel in the inventory's look: name band, gradient with the new level, cream body with
## the table, and a footer with the keys.
func _build_panel() -> void:
	var style: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM, 6)
	var header: Panel = Panel.new()
	var art: TextureRect = TextureRect.new()
	var footer: Panel = Panel.new()
	var footer_style: StyleBoxFlat = InventoryStyle.box(PANEL_FOOTER, 0)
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
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	_root.add_child(_panel)
	# A gold line just outside the panel's edge, the frame of the badge's gold.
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
	_table.columns = 3
	_table.position = Vector2(PANEL_SIDE, body_top + 16.0)
	_table.size = Vector2(PANEL_SIZE.x - PANEL_SIDE * 2.0, ROW_HEIGHT * 4.0)
	# No gaps between cells: the line under each row runs the whole width.
	_table.add_theme_constant_override(&"h_separation", 0)
	_table.add_theme_constant_override(&"v_separation", 0)
	_panel.add_child(_table)
	footer.add_theme_stylebox_override(&"panel", footer_style)
	footer.position = Vector2(0.0, PANEL_SIZE.y - PANEL_FOOTER_HEIGHT)
	footer.size = Vector2(PANEL_SIZE.x, PANEL_FOOTER_HEIGHT)
	_panel.add_child(footer)
	_footer = footer


## The banner at the top of the screen: "LEVEL UP" in gold over the new level, between two gold
## rules, on a soft dark shade that keeps it readable over a bright sky; the key that opens the
## panel under it.
func _build_banner() -> void:
	var shade: TextureRect = TextureRect.new()
	var kicker: Label = InventoryStyle.label("LEVEL UP", BANNER_TITLE_SIZE, BADGE_GOLD, 900)
	var hint: HBoxContainer = InventoryStyle.key_hint(
		[InputHints.key_of(TOGGLE_ACTION)], "to choose what grows", BANNER_HINT_SIZE, InventoryStyle.CREAM
	)
	var kicker_font: FontVariation = InventoryStyle.font(900)

	_banner.position = Vector2((REFERENCE_SIZE.x - BANNER_SIZE.x) * 0.5, BANNER_TOP)
	_banner.size = BANNER_SIZE
	_banner.pivot_offset = BANNER_SIZE * 0.5
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_root.add_child(_banner)
	shade.texture = _banner_shade_texture()
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.size = BANNER_SIZE
	_banner.add_child(shade)
	kicker_font.spacing_glyph = 8
	kicker.add_theme_font_override(&"font", kicker_font)
	_add_banner_line(kicker, 4.0, 88.0)
	_add_banner_line(_banner_level, 92.0, 54.0)
	hint.position = Vector2(0.0, 158.0)
	hint.size = Vector2(BANNER_SIZE.x, 44.0)
	_banner.add_child(hint)

	for side: float in [-1.0, 1.0]:
		_add_banner_rule(side)


func _add_banner_line(line: Label, top: float, height: float) -> void:
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.position = Vector2(0.0, top)
	line.size = Vector2(BANNER_SIZE.x, height)
	line.add_theme_color_override(&"font_outline_color", BANNER_OUTLINE)
	line.add_theme_constant_override(&"outline_size", 10)
	_banner.add_child(line)


## A gold rule beside "LEVEL UP", fading out away from the middle.
func _add_banner_rule(side: float) -> void:
	var rule: TextureRect = TextureRect.new()
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()
	var gap: float = BANNER_RULE_GAP

	ramp.set_color(0, Color(BADGE_GOLD, 0.0) if side < 0.0 else BADGE_GOLD)
	ramp.set_color(1, BADGE_GOLD if side < 0.0 else Color(BADGE_GOLD, 0.0))
	texture.gradient = ramp
	texture.width = 64
	texture.height = 2
	rule.texture = texture
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.size = Vector2(BANNER_RULE_WIDTH, 2.0)
	rule.position = Vector2(
		BANNER_SIZE.x * 0.5 + (gap if side > 0.0 else -gap - BANNER_RULE_WIDTH), 48.0
	)
	_banner.add_child(rule)


## Dark in the middle, clear at every edge.
static func _banner_shade_texture() -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, Color(0.0, 0.0, 0.0, BANNER_SHADE_ALPHA))
	ramp.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 32

	return texture


## The banner pops in, holds and goes by itself; a second level while it shows restarts it.
func _show_banner(new_level: int) -> void:
	if _banner_fade != null:
		_banner_fade.kill()

	_banner_level.text = "Level %d" % new_level
	_banner.visible = true
	_banner.modulate.a = 0.0
	_banner.scale = Vector2.ONE * BANNER_START_SCALE
	_banner_fade = _banner.create_tween()
	_banner_fade.tween_property(_banner, "modulate:a", 1.0, BANNER_IN_SECONDS)
	_banner_fade.parallel().tween_property(
		_banner, "scale", Vector2.ONE, BANNER_IN_SECONDS
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_fade.tween_interval(BANNER_HOLD_SECONDS)
	_banner_fade.tween_property(_banner, "modulate:a", 0.0, BANNER_OUT_SECONDS)
	_banner_fade.tween_callback(_banner.hide)


## A tabela do quadro: cada máximo de antes → agora com o ganho em verde, e as moedas em ouro.
func _fill_table() -> void:
	for cell in _table.get_children():
		cell.queue_free()

	_reached.text = "Level %d" % combat.level
	# The big line already says the level; this one only speaks up for several at once.
	_climb.text = climb_text()
	_next.text = "Next level  %d / %d XP" % [floori(combat.xp), roundi(combat.xp_needed())]

	for gain in _pool_gains():
		_add_row(
			gain[0], "%d  »  %d" % [gain[1], gain[2]], "+%d" % (gain[2] - gain[1]), GAIN_ON_CREAM
		)

	_add_row("Coins", "", "+%d" % _coins_since_seen, COINS_ON_CREAM)
	_fill_footer()


## The footer: with a point to put, which key puts it where; then how to close.
func _fill_footer() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var close: HBoxContainer = InventoryStyle.key_hint(
		[InputHints.key_of(TOGGLE_ACTION), "Esc"], "close", 20, FOOTER_INK
	)

	for old in _footer.get_children():
		_footer.remove_child(old)
		old.queue_free()

	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 18)
	row.size = _footer.size
	_footer.add_child(row)

	if combat.unspent_points > 0:
		row.add_child(
			InventoryStyle.label(POINTS_TEXT % combat.unspent_points, 20, COINS_ON_CREAM, 900)
		)

		for key in POINT_KEYS:
			row.add_child(
				InventoryStyle.key_hint(
					[OS.get_keycode_string(key)], SHORT_POOL_NAMES[POINT_KEYS[key]], 20, FOOTER_INK
				)
			)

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
