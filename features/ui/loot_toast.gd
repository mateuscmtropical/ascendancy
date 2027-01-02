class_name LootToast
extends CanvasLayer
## O aviso do que um bicho deixou, no jeito do aviso de coleta do Genshin e do Valheim: uma faixa
## escura com o ícone e "Boar Tusk  x1" entra presa ao canto de baixo à direita (fora da luta no
## meio da tela, das barras em cima à esquerda e das missões em cima à direita), fica um instante
## e some; várias coletas se empilham para cima, a mais nova embaixo, até MAX_ROWS. Toca o som da
## coleta. Só lê o sinal item_picked_up do Inventory.

const REFERENCE_HEIGHT: float = 1080.0
## Distance from the bottom right corner of the screen to the stack (pixels of a 1080 screen).
## Claude's number; the owner did not pick it.
const CORNER_MARGIN: Vector2 = Vector2(48.0, 64.0)
const ROW_SIZE: Vector2 = Vector2(330.0, 56.0)
const ROW_GAP: float = 6.0
const ICON_SIZE: float = 48.0
const MAX_ROWS: int = 5
const FADE_IN_SECONDS: float = 0.15
## Parada na tela: a faixa ficava 3,25 s inteira parada ao lado do bicho da câmera de luta
## (revisão de 13/12); agora some em ~2 s. Número do Claude, dono não escolheu.
const HOLD_SECONDS: float = 1.4
const FADE_OUT_SECONDS: float = 0.5
const BAG_FULL_TEXT: String = "Bag full: %s"
const PICKUP_SOUND: AudioStream = preload("res://art/audio/loot_pickup.wav")

@export var inventory: Inventory

var _stack: VBoxContainer = VBoxContainer.new()
var _icons: ItemIcons
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	layer = 5
	_icons = ItemIcons.shared_in(self)
	_sound.stream = PICKUP_SOUND
	_sound.bus = &"Effects"
	add_child(_sound)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override(&"separation", int(ROW_GAP))
	# The rows sit on the bottom of the stack, so a lone row is in the corner and older ones rise.
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.size = _stack_size()
	# A long line ("Bag full: Knight's Longsword") widens the stack: it grows to the left.
	_stack.resized.connect(_hold_to_corner)
	add_child(_stack)
	inventory.item_picked_up.connect(show_pickup)
	inventory.pickup_refused.connect(show_refused)
	get_viewport().size_changed.connect(_fit)
	_fit()


## The full stack (MAX_ROWS rows) on a screen of the given size, held to the bottom right corner,
## far from the level badge in the top left corner (LevelUpNotice.badge_rect_for).
static func stack_rect_for(screen: Vector2) -> Rect2:
	var size: Vector2 = _stack_size() * screen.y / REFERENCE_HEIGHT
	var margin: Vector2 = CORNER_MARGIN * screen.y / REFERENCE_HEIGHT

	return Rect2(screen - margin - size, size)


static func _stack_size() -> Vector2:
	return Vector2(ROW_SIZE.x, ROW_SIZE.y * MAX_ROWS + ROW_GAP * (MAX_ROWS - 1))


## Os ícones do que bicho, árvore e pedra deixam já ficam prontos na carga do mundo: o primeiro de
## cada um, no meio do estouro, compilava shader e parava o jogo 276 ms (2,2 s na primeira vez).
func prepare_icons() -> void:
	var kinds: Array = CreatureLoot.every_material() + GearRoll.wearable_kinds()

	kinds.append_array(GearRoll.KeepSets.items.keys())
	(kinds + WildsHarvest.ITEM_BY_SORT.values()).map(_icons.icon_for)


## Mostra uma coleta: a faixa nova entra e a mais velha sai se passou de MAX_ROWS.
func show_pickup(item: StringName, count: int) -> void:
	_show_row(_build_row(item, "%s  x%d" % [ItemCatalog.info(item)["name"], count]))


## A pick-up that did not fit: "Bag full: Iron Kettle Helm".
func show_refused(item: StringName) -> void:
	_show_row(_build_row(item, BAG_FULL_TEXT % ItemCatalog.info(item)["name"]))


func _show_row(row: PanelContainer) -> void:
	var tween: Tween

	_stack.add_child(row)

	if _stack.get_child_count() > MAX_ROWS:
		_drop_oldest()

	row.modulate.a = 0.0
	tween = row.create_tween()
	tween.tween_property(row, "modulate:a", 1.0, FADE_IN_SECONDS)
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_property(row, "modulate:a", 0.0, FADE_OUT_SECONDS)
	tween.tween_callback(row.queue_free)
	_sound.play()


## O texto de cada faixa na tela, de cima para baixo.
func shown_lines() -> Array[String]:
	var lines: Array[String] = []

	for row in _stack.get_children():
		lines.append(row.get_meta(&"line"))

	return lines


func _build_row(item: StringName, line: String) -> PanelContainer:
	var row: PanelContainer = PanelContainer.new()
	var line_box: HBoxContainer = HBoxContainer.new()
	var icon: TextureRect = TextureRect.new()
	var rarity: int = ItemCatalog.info(item)["rarity"]
	var style: StyleBoxFlat = InventoryStyle.box(InventoryStyle.NIGHT, int(ROW_SIZE.y * 0.5))
	var text: Label = InventoryStyle.label(line, 24, InventoryStyle.CREAM, 800)

	style.border_color = InventoryStyle.HEADER_BY_RARITY[rarity]
	style.border_width_left = 6
	style.content_margin_left = 14.0
	style.content_margin_right = 18.0
	row.add_theme_stylebox_override(&"panel", style)
	row.custom_minimum_size = ROW_SIZE
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta(&"line", line)
	icon.texture = _icons.icon_for(item)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line_box.add_theme_constant_override(&"separation", 12)
	line_box.add_child(icon)
	line_box.add_child(text)
	row.add_child(line_box)

	return row


func _drop_oldest() -> void:
	var oldest: Node = _stack.get_child(0)

	_stack.remove_child(oldest)
	oldest.queue_free()


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = screen.y / REFERENCE_HEIGHT

	_stack.scale = Vector2(scale, scale)
	_hold_to_corner()


## The stack's bottom right corner on the corner of the screen, however wide its rows are.
func _hold_to_corner() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var margin: Vector2 = CORNER_MARGIN * screen.y / REFERENCE_HEIGHT

	_stack.position = screen - margin - _stack.size * _stack.scale
