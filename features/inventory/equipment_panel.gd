class_name EquipmentPanel
extends Control
## The Equipment tab of the inventory, in the place of the grid: the hero's board with what all
## the worn pieces add up to (defense and how much of a blow still gets through, health and stamina
## added, the weapon in hand in real values, and the load, light or heavy, PlayerOutfit). The
## pieces themselves are on the figure in the middle (HeroDoll).

const TOTALS_RECT: Rect2 = Rect2(186.0, 130.0, 640.0, 780.0)
const HEADER_HEIGHT: float = 72.0

var _totals: Label = InventoryStyle.label("", 28, InventoryStyle.CREAM_TEXT, 800)


func _ready() -> void:
	var board: Panel = Panel.new()
	var header: Panel = Panel.new()
	var title: Label = InventoryStyle.label("Hero", 38, Color.WHITE, 800)

	mouse_filter = Control.MOUSE_FILTER_IGNORE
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


## Refills the board with what inventory wears now.
func show_inventory(inventory: Inventory) -> void:
	_totals.text = totals_text(inventory)


## O texto do quadro do herói: uma linha por total.
static func totals_text(inventory: Inventory) -> String:
	var defense: float = inventory.total_stat(ItemCatalog.Stat.DEFENSE)
	var sword: StringName = inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND)
	var weapon: Dictionary = ItemCatalog.stats_of(sword)
	var moveset: FighterMoves.Moveset = ItemCatalog.moveset_of(sword)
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
		_weapon_text(ItemCatalog.Stat.POWER, weapon.get(ItemCatalog.Stat.POWER, 1.0), moveset),
		_weapon_text(ItemCatalog.Stat.SPEED, weapon.get(ItemCatalog.Stat.SPEED, 1.0), moveset),
		_weapon_text(ItemCatalog.Stat.REACH, weapon.get(ItemCatalog.Stat.REACH, 0.0), moveset),
		(
			"Load  %d / %d  (%s)"
			% [load, PlayerOutfit.LOAD_LIMIT, HeroDoll.LOAD_NAMES[PlayerOutfit.is_heavy(load)]]
		),
	]

	return "\n".join(lines)


static func _weapon_text(
	stat: ItemCatalog.Stat, raw: float, moveset: FighterMoves.Moveset
) -> String:
	return ItemCatalog.stat_text(stat, ItemCatalog.shown_value(stat, raw, moveset))
