class_name LevelPointRows
extends VBoxContainer
## The level panel's body (LevelUpNotice): one row per attribute (HeroAttributes) with its level,
## a bar that fills to HeroAttributes.MAX_LEVEL, what it does, and − / + buttons. The points are
## only planned here, each where the player wants it: nothing is spent until confirm() (Enter or
## the Confirm button), and undo() or closing the panel gives them all back. The owner, 15/12: a
## key spent the point at once with no way back, and several levels' points could only go on one
## attribute.

signal plan_changed

const ROW_HEIGHT: float = 50.0
const NAME_WIDTH: float = 170.0
const BAR_SIZE: Vector2 = Vector2(250.0, 16.0)
## Fits "99 → 100".
const LEVEL_WIDTH: float = 112.0
const DETAIL_WIDTH: float = 150.0
const BUTTON_SIDE: float = 34.0
const TEXT_SIZE: int = 24
const BAR_BACK: Color = Color(0.29, 0.33, 0.4, 0.18)
const BAR_FILL: Color = Color("6a7fa8")
## The planned part of the bar, in the level badge's gold.
const BAR_PLANNED: Color = Color("e8b64c")
const PLANNED_INK: Color = Color("2f8a3f")
const PERCENT_TEXT: String = "+%d%% damage"
const PLAN_BUTTON_INK: Color = Color("4a2f0c")

var combat: PlayerCombat
var vitals: Vitals

var _plan: Dictionary[HeroAttributes.Stat, int] = {}
## Per attribute: the bar's filled and planned parts, the level and detail labels, the buttons.
var _fills: Dictionary[HeroAttributes.Stat, ColorRect] = {}
var _planned_fills: Dictionary[HeroAttributes.Stat, ColorRect] = {}
var _levels: Dictionary[HeroAttributes.Stat, Label] = {}
var _details: Dictionary[HeroAttributes.Stat, Label] = {}
var _minus: Dictionary[HeroAttributes.Stat, Button] = {}
var _plus: Dictionary[HeroAttributes.Stat, Button] = {}
var _sounds: InventorySounds = InventorySounds.new()


func setup(player_combat: PlayerCombat, player_vitals: Vitals) -> void:
	combat = player_combat
	vitals = player_vitals
	add_theme_constant_override(&"separation", 0)
	if _sounds.get_parent() == null:
		add_child(_sounds)

	for stat: HeroAttributes.Stat in HeroAttributes.NAME_BY_STAT:
		_plan[stat] = 0
		add_child(_row(stat))

	refresh()


## One more point planned on stat, if a point is left and the attribute has room.
func add(stat: HeroAttributes.Stat) -> bool:
	if points_left() <= 0 or not combat.attributes.can_raise(stat, _plan[stat] + 1):
		return false

	_plan[stat] += 1
	_play_sound(InventorySounds.Kind.SELECT)
	_changed()

	return true


## One planned point taken back from stat.
func remove(stat: HeroAttributes.Stat) -> bool:
	if _plan[stat] <= 0:
		return false

	_plan[stat] -= 1
	_play_sound(InventorySounds.Kind.UNEQUIP)
	_changed()

	return true


## Every planned point back.
func undo() -> void:
	var had_plan: bool = planned_total() > 0

	_clear_plan()
	if had_plan:
		_play_sound(InventorySounds.Kind.CLOSE)


## Spends the plan (PlayerCombat.spend_points); false when nothing is planned.
func confirm() -> bool:
	var plan: Dictionary[HeroAttributes.Stat, int] = {}

	for stat in _plan:
		if _plan[stat] > 0:
			plan[stat] = _plan[stat]

	if plan.is_empty() or not combat.spend_points(plan):
		return false

	_play_sound(InventorySounds.Kind.EQUIP)
	_clear_plan()

	return true


func _clear_plan() -> void:
	for stat in _plan:
		_plan[stat] = 0

	_changed()


func _play_sound(kind: InventorySounds.Kind) -> void:
	if _sounds.is_inside_tree():
		_sounds.play(kind)


func planned(stat: HeroAttributes.Stat) -> int:
	return _plan[stat]


func planned_total() -> int:
	var total: int = 0

	for stat in _plan:
		total += _plan[stat]

	return total


## Points not spent and not planned yet.
func points_left() -> int:
	return combat.unspent_points - planned_total()


## The bar of stat as shares of the top: x = the level now, y = with the planned points.
func bar_shares(stat: HeroAttributes.Stat) -> Vector2:
	var level: int = combat.attributes.level_of(stat)
	var top: float = HeroAttributes.MAX_LEVEL

	return Vector2(level / top, (level + _plan[stat]) / top)


## The row's words, for the tests ("Strength  10 → 12  +10% damage").
func row_text(stat: HeroAttributes.Stat) -> String:
	return (
		"%s  %s  %s" % [HeroAttributes.NAME_BY_STAT[stat], _levels[stat].text, _details[stat].text]
	)


func refresh() -> void:
	for stat in _plan:
		var shares: Vector2 = bar_shares(stat)
		var level: int = combat.attributes.level_of(stat)
		var has_plan: bool = _plan[stat] > 0

		_fills[stat].size = Vector2(BAR_SIZE.x * shares.x, BAR_SIZE.y)
		_planned_fills[stat].position.x = BAR_SIZE.x * shares.x
		_planned_fills[stat].size = Vector2(BAR_SIZE.x * (shares.y - shares.x), BAR_SIZE.y)
		_levels[stat].text = "%d → %d" % [level, level + _plan[stat]] if has_plan else str(level)
		_levels[stat].add_theme_color_override(
			&"font_color", PLANNED_INK if has_plan else InventoryStyle.CREAM_TEXT
		)
		_details[stat].text = _detail(stat, level, level + _plan[stat])
		_minus[stat].disabled = not has_plan
		_plus[stat].disabled = (
			points_left() <= 0 or not combat.attributes.can_raise(stat, _plan[stat] + 1)
		)


## What stat does with the planned points (the level column already shows "now → then").
func _detail(stat: HeroAttributes.Stat, now: int, then: int) -> String:
	return _effect(stat, now, then - now)


func _effect(stat: HeroAttributes.Stat, level: int, more: int) -> String:
	if HeroAttributes.POOL_BY_STAT.has(stat):
		var maximum: float = vitals.maximum(HeroAttributes.POOL_BY_STAT[stat])
		var gain: float = (
			HeroAttributes.gained(stat, level + more) - HeroAttributes.gained(stat, level)
		)

		return str(int(maximum + gain))

	var damage: String = (
		PERCENT_TEXT % roundi((HeroAttributes.damage_scale_at(stat, level + more) - 1.0) * 100.0)
	)

	if stat == HeroAttributes.Stat.INTELLIGENCE:
		return "%s\n%s" % [damage, HeroAttributes.next_spell_text(level + more)]

	return damage


func _changed() -> void:
	refresh()
	plan_changed.emit()


func _row(stat: HeroAttributes.Stat) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var name_label: Label = _cell(HeroAttributes.NAME_BY_STAT[stat], NAME_WIDTH, 700)
	var bar: Panel = Panel.new()
	var fill: ColorRect = ColorRect.new()
	var planned_fill: ColorRect = ColorRect.new()

	row.custom_minimum_size.y = ROW_HEIGHT
	row.add_theme_constant_override(&"separation", 10)
	row.add_child(name_label)
	bar.custom_minimum_size = BAR_SIZE
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override(&"panel", InventoryStyle.box(BAR_BACK, 4))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.color = BAR_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	planned_fill.color = BAR_PLANNED
	planned_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(fill)
	bar.add_child(planned_fill)
	row.add_child(bar)
	_fills[stat] = fill
	_planned_fills[stat] = planned_fill
	_levels[stat] = _cell("", LEVEL_WIDTH, 900)
	_levels[stat].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_levels[stat])
	_details[stat] = _cell("", DETAIL_WIDTH, 700)
	_details[stat].add_theme_font_size_override(&"font_size", TEXT_SIZE - 6)
	_details[stat].add_theme_constant_override(&"line_spacing", -4)
	row.add_child(_details[stat])
	_minus[stat] = _button("−", remove.bind(stat))
	_plus[stat] = _button("+", add.bind(stat))
	row.add_child(_minus[stat])
	row.add_child(_plus[stat])

	return row


func _cell(text: String, width: float, weight: int) -> Label:
	var cell: Label = InventoryStyle.label(text, TEXT_SIZE, InventoryStyle.CREAM_TEXT, weight)

	cell.custom_minimum_size = Vector2(width, ROW_HEIGHT)
	cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell.clip_text = true

	return cell


func _button(text: String, on_press: Callable) -> Button:
	var button: Button = Button.new()

	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2.ONE * BUTTON_SIDE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override(&"font", InventoryStyle.font(900))
	button.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	button.add_theme_stylebox_override(&"normal", InventoryStyle.box(InventoryStyle.BEIGE, 6))
	button.add_theme_stylebox_override(
		&"hover", InventoryStyle.box(InventoryStyle.BEIGE.lightened(0.2), 6)
	)
	button.add_theme_stylebox_override(&"pressed", InventoryStyle.box(BAR_PLANNED, 6))
	button.add_theme_color_override(&"font_color", PLAN_BUTTON_INK)
	button.add_theme_color_override(&"font_hover_color", PLAN_BUTTON_INK)
	button.add_theme_color_override(&"font_disabled_color", Color(PLAN_BUTTON_INK, 0.3))
	button.add_theme_stylebox_override(
		&"disabled", InventoryStyle.box(Color(InventoryStyle.BEIGE, 0.35), 6)
	)
	button.pressed.connect(func() -> void: on_press.call())

	return button


## The footer's Confirm and Undo buttons of the level panel, in the badge's gold.
static func plan_button(text: String, on_press: Callable) -> Button:
	var button: Button = Button.new()

	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override(&"font", InventoryStyle.font(900))
	button.add_theme_font_size_override(&"font_size", 18)
	button.add_theme_color_override(&"font_color", PLAN_BUTTON_INK)
	button.add_theme_color_override(&"font_hover_color", PLAN_BUTTON_INK)
	button.add_theme_color_override(&"font_disabled_color", Color(PLAN_BUTTON_INK, 0.4))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(0.0, 34.0)
	button.add_theme_stylebox_override(&"normal", _padded(BAR_PLANNED))
	button.add_theme_stylebox_override(&"hover", _padded(BAR_PLANNED.lightened(0.2)))
	button.add_theme_stylebox_override(&"disabled", _padded(Color(BAR_PLANNED, 0.35)))
	button.pressed.connect(func() -> void: on_press.call())

	return button


## The footer buttons' box, with room around the words.
static func _padded(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = InventoryStyle.box(color, 8)

	style.content_margin_left = 14.0
	style.content_margin_right = 14.0

	return style
