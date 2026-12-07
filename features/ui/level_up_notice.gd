class_name LevelUpNotice
extends CanvasLayer
## A subida de nível sem parar a luta, no jeito da marca de recompensa do Genshin: ao subir, um
## selo dourado pequeno ("Level Up! · L") aparece embaixo das barras, com o som do nível, e fica
## até o jogador olhar. A tecla level_up (L), ou o clique no selo com o mouse solto, abre o quadro
## "Congratulations / Level Up" com o que ganhou desde a última vez (nível, máximos de vida, mana e
## estamina de antes e de agora, moedas); abrir apaga o selo. O quadro não pausa: o jogo segue
## atrás e L ou Esc fecham. Vários níveis de uma vez somam num selo só. Os números vêm do
## PlayerCombat e do Vitals; aqui só se lembra os máximos da última olhada para mostrar a
## diferença. Porquês em docs/review/economia_referencias.md.

signal opened

const TOGGLE_ACTION: StringName = &"level_up"
const CLOSE_ACTION: StringName = &"toggle_menu"
const REFERENCE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
## Selo embaixo das barras do canto de cima à esquerda (VitalsHud.CORNER_MARGIN).
const BADGE_RECT: Rect2 = Rect2(48.0, 96.0, 250.0, 52.0)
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
var _rows: VBoxContainer = VBoxContainer.new()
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

	_fill_rows(gained_lines())
	_remember_now()
	pending_levels = 0
	_badge.visible = false
	_fanfare.play()
	opened.emit()


## As linhas do quadro: o nível, cada máximo de antes e de agora e as moedas ganhas.
func gained_lines() -> Array[String]:
	var lines: Array[String] = ["Level  %d  →  %d" % [_seen_level, combat.level]]

	for pool in POOL_NAMES:
		lines.append(
			"%s  %d  →  %d" % [POOL_NAMES[pool], _seen_maximums[pool], vitals.maximum(pool)]
		)

	lines.append("Coins  +%d" % _coins_since_seen)

	return lines


func _on_leveled_up(new_level: int) -> void:
	pending_levels += 1
	_coins_since_seen += PlayerCombat.coins_for_level(new_level)
	_badge.text = "Level Up!  x%d" % pending_levels if pending_levels > 1 else "Level Up!"
	_badge.text += "   [%s]" % InputHints.key_of(TOGGLE_ACTION)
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
	var style: StyleBoxFlat = InventoryStyle.box(BADGE_GOLD, int(BADGE_RECT.size.y * 0.5))
	var hover: StyleBoxFlat = InventoryStyle.box(
		BADGE_GOLD.lightened(0.2), int(BADGE_RECT.size.y * 0.5)
	)
	var pulse: Tween

	style.border_color = Color(1.0, 0.97, 0.85)
	style.set_border_width_all(2)
	style.shadow_color = Color(BADGE_GOLD, 0.5)
	style.shadow_size = 10
	_badge.focus_mode = Control.FOCUS_NONE
	_badge.add_theme_font_override(&"font", InventoryStyle.font(900))
	_badge.add_theme_font_size_override(&"font_size", 22)
	_badge.add_theme_color_override(&"font_color", Color("4a2f0c"))
	_badge.add_theme_color_override(&"font_hover_color", Color("4a2f0c"))
	_badge.add_theme_stylebox_override(&"normal", style)
	_badge.add_theme_stylebox_override(&"hover", hover)
	_badge.add_theme_stylebox_override(&"pressed", style)
	_badge.size = BADGE_RECT.size
	_badge.visible = false
	_badge.pressed.connect(set_open.bind(true))
	add_child(_badge)
	pulse = _badge.create_tween().set_loops()
	pulse.tween_property(_badge, "modulate", Color(1.15, 1.1, 0.95), BADGE_PULSE_SECONDS)
	pulse.tween_property(_badge, "modulate", Color.WHITE, BADGE_PULSE_SECONDS)


func _build_panel() -> void:
	var style: StyleBoxFlat = InventoryStyle.box(InventoryStyle.NIGHT, 18)
	var title: Label = InventoryStyle.label("Congratulations!", 52, BADGE_GOLD, 900)
	var subtitle: Label = InventoryStyle.label("Level Up", 30, InventoryStyle.BEIGE, 800)
	var hint_text: String = "%s or Esc to close" % InputHints.key_of(TOGGLE_ACTION)
	var hint: Label = InventoryStyle.label(hint_text, 22, Color(InventoryStyle.BEIGE, 0.7))

	style.border_color = Color(InventoryStyle.BEIGE, 0.6)
	style.set_border_width_all(2)
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.position = (REFERENCE_SIZE - PANEL_SIZE) * 0.5
	_panel.size = PANEL_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	_root.add_child(_panel)
	_add_centered(title, 40.0, 70.0)
	_add_centered(subtitle, 112.0, 44.0)
	_rows.position = Vector2(80.0, 190.0)
	_rows.size = Vector2(PANEL_SIZE.x - 160.0, 280.0)
	_rows.add_theme_constant_override(&"separation", 14)
	_panel.add_child(_rows)
	_add_centered(hint, PANEL_SIZE.y - 56.0, 32.0)


func _add_centered(line: Label, top: float, height: float) -> void:
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.position = Vector2(0.0, top)
	line.size = Vector2(PANEL_SIZE.x, height)
	_panel.add_child(line)


func _fill_rows(lines: Array[String]) -> void:
	for row in _rows.get_children():
		row.queue_free()

	for line in lines:
		_rows.add_child(InventoryStyle.label(line, 30, InventoryStyle.CREAM, 700))


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = screen.y / REFERENCE_SIZE.y

	_root.scale = Vector2(scale, scale)
	_root.position = Vector2((screen.x - REFERENCE_SIZE.x * scale) * 0.5, 0.0)
	_badge.scale = Vector2(scale, scale)
	_badge.position = badge_rect_for(screen).position
