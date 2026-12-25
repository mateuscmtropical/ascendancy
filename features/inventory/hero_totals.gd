class_name HeroTotals
extends GridContainer
## What all the worn pieces add up to, under the hero's figure: health, stamina and defense on the
## left; the damage of each hand, how much of a blow still gets through and the load on the right.
## Past the limit the load is written in a warning colour (it slows the stamina, PlayerOutfit).

const LOAD_NAMES: Dictionary[bool, String] = {false: "Light", true: "Heavy"}
## With a weapon in the left hand the damage is of both, right then left, as Elden Ring lists them.
const DAMAGE_NAMES: Dictionary[bool, String] = {false: "Damage", true: "Damage R / L"}
const FONT_SIZE: int = 22
const LINE_SIZE: Vector2 = Vector2(232.0, 32.0)
const COLUMN_GAP: int = 36
const WARNING: Color = Color("ff8f66")

var _name_labels: Array[Label] = []
var _value_labels: Array[Label] = []


func _ready() -> void:
	columns = 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"h_separation", COLUMN_GAP)
	add_theme_constant_override(&"v_separation", 0)


func show_inventory(inventory: Inventory) -> void:
	var totals: Array[Array] = totals_of(inventory)

	for index in totals.size():
		var total: Array = totals[index]
		var ink: Color = WARNING if total[2] else InventoryStyle.CREAM

		if index >= _name_labels.size():
			_add_line(total[0], total[1], ink)
		else:
			_name_labels[index].text = total[0]
			_value_labels[index].text = total[1]
			_value_labels[index].add_theme_color_override(&"font_color", ink)


## Each total as [name, value, is a warning], row by row.
static func totals_of(inventory: Inventory) -> Array[Array]:
	var defense: float = inventory.total_stat(ItemCatalog.Stat.DEFENSE)
	var load: float = inventory.total_stat(ItemCatalog.Stat.WEIGHT)
	var is_heavy: bool = PlayerOutfit.is_heavy(load)
	var has_left: bool = ItemStats.left_hand_damage(inventory) > 0.0

	return [
		["Health", _pool_text(inventory, Vitals.Pool.HEALTH, ItemCatalog.Stat.HEALTH), false],
		[DAMAGE_NAMES[has_left], _damage_text(inventory), false],
		["Stamina", _pool_text(inventory, Vitals.Pool.STAMINA, ItemCatalog.Stat.STAMINA), false],
		["Damage taken", "%d%%" % roundi(100.0 * Vitals.passing_share(defense)), false],
		["Defense", "%d" % defense, false],
		["Load", "%d / %d  %s" % [load, PlayerOutfit.LOAD_LIMIT, LOAD_NAMES[is_heavy]], is_heavy],
	]


## The totals as text, one per line ("Defense  20").
static func text_of(inventory: Inventory) -> String:
	var lines: PackedStringArray = []

	for total in totals_of(inventory):
		lines.append("%s  %s" % [total[0], total[1]])

	return "\n".join(lines)


## The damage of the right hand (bare, its punch) and, with a weapon in the left one, of that too.
static func _damage_text(inventory: Inventory) -> String:
	var right: String = "%d" % ItemStats.right_hand_damage(inventory)
	var left: float = ItemStats.left_hand_damage(inventory)

	return "%s / %d" % [right, left] if left > 0.0 else right


## The bar's full size: the hero's own plus what the worn pieces add. Summed here and not read from
## Vitals, which hears of a change of clothes in the same moment, maybe later.
static func _pool_text(inventory: Inventory, pool: Vitals.Pool, stat: ItemCatalog.Stat) -> String:
	var own: float = 0.0 if inventory.vitals == null else inventory.vitals.max_by_pool[pool]

	return "%d" % (own + inventory.total_stat(stat))


func _add_line(total_name: String, value: String, ink: Color) -> void:
	var line: HBoxContainer = HBoxContainer.new()
	var name_label: Label = InventoryStyle.label(total_name, FONT_SIZE, InventoryStyle.BEIGE, 700)
	var value_label: Label = InventoryStyle.label(value, FONT_SIZE, ink, 800)

	line.custom_minimum_size = LINE_SIZE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	line.add_child(value_label)
	add_child(line)
	_name_labels.append(name_label)
	_value_labels.append(value_label)
