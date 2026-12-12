class_name EquipmentPanel
extends Control
## A aba Equipment do inventário: um cartão por lugar do corpo (arma, escudo, cabeça, corpo, capa,
## mãos e pernas, como os quatro lugares de armadura do Elden Ring e do Bloodborne mais a capa e
## as mãos de luta), vazio quando nada está vestido ali, e à direita o quadro do herói com a soma
## dos status: defesa e quanto do dano ainda passa, vida e estamina a mais, a arma na mão e a
## carga (leve ou pesada, PlayerOutfit). Clicar num cartão leva à aba da peça, já escolhida.

signal item_chosen(item: StringName)

const SLOTS_ORIGIN: Vector2 = Vector2(250.0, 150.0)
const SLOT_COLUMNS: int = 4
const SLOT_GAP: float = 26.0
const TOTALS_RECT: Rect2 = Rect2(1246.0, 150.0, 616.0, 780.0)
const HEADER_HEIGHT: float = 72.0
const EMPTY_TEXT: String = "Empty"
const LOAD_NAMES: Dictionary[bool, String] = {false: "Light", true: "Heavy"}

var _slots: GridContainer = GridContainer.new()
var _totals: Label = InventoryStyle.label("", 28, InventoryStyle.CREAM_TEXT, 800)
var _icons: ItemIcons


func _init(icons: ItemIcons) -> void:
	_icons = icons


func _ready() -> void:
	var board: Panel = Panel.new()
	var header: Panel = Panel.new()
	var title: Label = InventoryStyle.label("Hero", 38, Color.WHITE, 800)

	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slots.columns = SLOT_COLUMNS
	_slots.position = SLOTS_ORIGIN
	_slots.add_theme_constant_override(&"h_separation", int(SLOT_GAP))
	_slots.add_theme_constant_override(&"v_separation", int(SLOT_GAP))
	add_child(_slots)
	board.add_theme_stylebox_override(&"panel", InventoryStyle.box(InventoryStyle.CREAM, 6))
	board.position = TOTALS_RECT.position
	board.size = TOTALS_RECT.size
	add_child(board)
	header.add_theme_stylebox_override(&"panel", InventoryStyle.box(InventoryStyle.CREAM_TEXT, 0))
	header.size = Vector2(TOTALS_RECT.size.x, HEADER_HEIGHT)
	board.add_child(header)
	title.position = Vector2(30.0, 10.0)
	header.add_child(title)
	_totals.position = Vector2(30.0, HEADER_HEIGHT + 30.0)
	_totals.size = TOTALS_RECT.size - Vector2(60.0, HEADER_HEIGHT + 60.0)
	_totals.add_theme_constant_override(&"line_spacing", 14)
	board.add_child(_totals)


## Refaz os cartões e o quadro com o que o inventário tem vestido agora.
func show_inventory(inventory: Inventory) -> void:
	for cell in _slots.get_children():
		_slots.remove_child(cell)
		cell.queue_free()

	for slot in ItemCatalog.SLOT_NAMES:
		_add_slot(slot, inventory.equipped_in(slot))

	_totals.text = totals_text(inventory)


## O texto do quadro do herói: uma linha por total.
static func totals_text(inventory: Inventory) -> String:
	var defense: float = inventory.total_stat(ItemCatalog.Stat.DEFENSE)
	var weapon: Dictionary = ItemCatalog.stats_of(inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND))
	var load: float = inventory.total_stat(ItemCatalog.Stat.WEIGHT)
	var lines: PackedStringArray = [
		"Defense  %d" % defense,
		"Damage taken  %d%%" % roundi(100.0 * Vitals.passing_share(defense)),
		ItemCatalog.stat_text(
			ItemCatalog.Stat.HEALTH, inventory.total_stat(ItemCatalog.Stat.HEALTH)
		),
		ItemCatalog.stat_text(
			ItemCatalog.Stat.STAMINA, inventory.total_stat(ItemCatalog.Stat.STAMINA)
		),
		ItemCatalog.stat_text(ItemCatalog.Stat.POWER, weapon.get(ItemCatalog.Stat.POWER, 1.0)),
		ItemCatalog.stat_text(ItemCatalog.Stat.SPEED, weapon.get(ItemCatalog.Stat.SPEED, 1.0)),
		ItemCatalog.stat_text(ItemCatalog.Stat.REACH, weapon.get(ItemCatalog.Stat.REACH, 0.0)),
		(
			"Load  %d / %d  (%s)"
			% [load, PlayerOutfit.LOAD_LIMIT, LOAD_NAMES[PlayerOutfit.is_heavy(load)]]
		),
	]

	return "\n".join(lines)


## Cada lugar: o nome em cima e o cartão da peça, ou um cartão vazio.
func _add_slot(slot: ItemCatalog.Slot, item: StringName) -> void:
	var cell: VBoxContainer = VBoxContainer.new()
	var name_label: Label = InventoryStyle.label(
		ItemCatalog.SLOT_NAMES[slot], 24, InventoryStyle.BEIGE, 800
	)
	var card: Control = _empty_card() if item.is_empty() else _item_card(item)

	cell.add_child(name_label)
	cell.add_child(card)
	_slots.add_child(cell)


func _item_card(item: StringName) -> ItemCard:
	var card: ItemCard = ItemCard.new(item, 1, _icons.icon_for(item), true)

	card.pressed.connect(func() -> void: item_chosen.emit(item))

	return card


func _empty_card() -> Panel:
	var card: Panel = Panel.new()
	var text: Label = InventoryStyle.label(EMPTY_TEXT, 22, Color(InventoryStyle.BEIGE, 0.7))

	card.custom_minimum_size = ItemCard.CARD_SIZE
	card.add_theme_stylebox_override(&"panel", InventoryStyle.box(Color(1, 1, 1, 0.08), 8))
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(text)

	return card
