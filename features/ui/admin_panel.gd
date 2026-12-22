class_name AdminPanel
extends CanvasLayer
## The admin (GM) panel for testing: sets the hero's level, points, attributes and coins at will,
## and refills the bars. The owner, 15/12: "um menu do admin/gm pra eu poder mudar meus status a
## vontade". References: the Skyrim/Fallout console (the key at the top left, under Esc, and
## player.setav to set an attribute) and the debug menus of Nintendo/FromSoftware builds (a plain
## list of values with − and +), and their god mode (tgm: no damage, nothing spent). Shift + a
## button steps by SHIFT_STEP, a button held down goes on by itself and a click on the number lets
## it be typed (the owner, 20/12). "Unlock all" is Skyrim's player.additem and tmm 1 (every map
## marker): one of every item of the catalogues (a pile of each consumable) and the whole map. Only
## in debug builds (the editor and jogar.bat); a release build never shows it. It does not
## pause, like the level panel.

## The corner key is missing on compact keyboards (the owner did not find the panel, 20/12): F1 and
## the Esc menu's button open it too.
const TOGGLE_KEYS: Array[Key] = [KEY_QUOTELEFT, KEY_F1]
const GROUP: StringName = &"admin_panel"
## The open screens that free the mouse (this one and the level panel): the last one to close
## gives it back to the camera.
const MOUSE_GROUP: StringName = &"frees_mouse"
const SHIFT_STEP: int = 5
const COINS_STEP: int = 100
## A held button: the wait before it repeats, then the time between steps (about a key's repeat).
const HOLD_DELAY_SECONDS: float = 0.4
const HOLD_EVERY_SECONDS: float = 0.06
## How many of each thing that is eaten or drunk the unlock gives.
const CONSUMABLE_PILE: int = 20
const PANEL_RECT: Rect2 = Rect2(40.0, 140.0, 430.0, 640.0)
const ROW_HEIGHT: float = 44.0
const TEXT_SIZE: int = 22
const TITLE: String = "Admin"
const LEVEL_ROW: String = "Level"
const POINTS_ROW: String = "Points"
const COINS_ROW: String = "Coins"
## The most that can be typed; the levels stop at HeroAttributes.MAX_LEVEL.
const TOP_BY_ROW: Dictionary[String, int] = {POINTS_ROW: 999, COINS_ROW: 999999}
const PANEL_BACK: Color = Color(0.11, 0.13, 0.19, 0.94)
const FIELD_BACK: Color = Color(1.0, 1.0, 1.0, 0.08)
const FIELD_TYPING: Color = Color(1.0, 1.0, 1.0, 0.22)
const PANEL_TEXT: Color = Color("ece5d8")
const TITLE_INK: Color = Color("e8b64c")
const GOD_TEXT: String = "God mode (tgm): %s"

@export var combat: PlayerCombat
@export var vitals: Vitals
@export var inventory: Inventory
@export var world_map: WorldMapScreen

var _panel: Panel = Panel.new()
var _blocker: ColorRect = ColorRect.new()
var _values: Dictionary[String, NumberField] = {}
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
## Row name → [what it shows, what a step of n does].
var _rows: Dictionary[String, Array] = {}
var _god: Button
var _hold: Timer = Timer.new()
## What the held button does at each repeat.
var _held_step: Callable


func _ready() -> void:
	layer = 20
	add_to_group(MOUSE_GROUP)
	add_to_group(GROUP)
	_rows = {
		LEVEL_ROW: [func() -> int: return combat.level, _step_level],
		POINTS_ROW: [func() -> int: return combat.unspent_points, _step_points],
		COINS_ROW: [func() -> int: return inventory.coins, _step_coins],
	}

	for stat: HeroAttributes.Stat in HeroAttributes.NAME_BY_STAT:
		_rows[HeroAttributes.NAME_BY_STAT[stat]] = [
			combat.attributes.level_of.bind(stat), _step_attribute.bind(stat)
		]

	_build()
	_hold.one_shot = true
	_hold.timeout.connect(_repeat_step.bind(HOLD_EVERY_SECONDS))
	add_child(_hold)
	_panel.visible = false
	_blocker.visible = false
	set_process_input(OS.is_debug_build())


func is_open() -> bool:
	return _panel.visible


func set_open(should_open: bool) -> void:
	if should_open == is_open():
		return

	_hold.stop()
	_panel.visible = should_open
	_blocker.visible = should_open

	if should_open:
		_mouse_mode_before = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		refresh()
	elif Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not others_hold_mouse(self):
		Input.mouse_mode = _mouse_mode_before


## Steps the row by n (negative goes down), as the − and + buttons do.
func step(row: String, n: int) -> void:
	_rows[row][1].call(n)
	# The level panel, if open, shows the new numbers (and drops a plan the points no longer pay).
	combat.points_changed.emit()
	refresh()


## Is another screen of MOUSE_GROUP still open (so me closing must leave the mouse free)?
static func others_hold_mouse(me: Node) -> bool:
	return me.get_tree().get_nodes_in_group(MOUSE_GROUP).any(
		func(other: Node) -> bool: return other != me and other.call(&"is_open")
	)


## Turns god mode on or off (the panel's tgm button); on, the bars start full (a spell needs its
## mana in the bar even when nothing is spent).
func set_god_mode(is_on: bool) -> void:
	vitals.god_mode = is_on

	if is_on:
		vitals.refill()

	_god.text = GOD_TEXT % ("on" if is_on else "off")


## One of every item the bag misses (the admin skips the bag's limit), the whole map open and
## intelligence for every spell.
func unlock_all() -> void:
	var items: Array = ItemCatalog.ITEMS.keys() + GatheredItems.ITEMS.keys() + Jewels.ITEMS.keys()
	var wanted_mind: int = HeroAttributes.INTELLIGENCE_BY_SPELL.values().max()
	var mind: String = HeroAttributes.NAME_BY_STAT[HeroAttributes.Stat.INTELLIGENCE]

	step(mind, maxi(0, wanted_mind - value_of(mind)))
	vitals.refill()

	for item: StringName in items:
		var is_eaten: bool = ItemCatalog.info(item)["tab"] == ItemCatalog.Tab.CONSUMABLES
		var wanted: int = CONSUMABLE_PILE if is_eaten else 1

		if inventory.count_of(item) < wanted:
			inventory.add_item(item, wanted - inventory.count_of(item))

	if world_map != null:
		world_map.explored.reveal_all()


## The whole hero at the top or at the bottom at once: level, every attribute and coins (the
## owner, 21/12: the button moved only the attributes). No points are left to put: at the top there
## is nowhere to put them.
func set_everything(is_max: bool) -> void:
	var level: int = HeroAttributes.MAX_LEVEL if is_max else 1
	var notice: LevelUpNotice = get_parent().get_node_or_null(^"LevelUpNotice")

	for row: String in [LEVEL_ROW] + HeroAttributes.NAME_BY_STAT.values():
		step(row, level - value_of(row))

	step(POINTS_ROW, -value_of(POINTS_ROW))
	step(COINS_ROW, (TOP_BY_ROW[COINS_ROW] if is_max else 0) - value_of(COINS_ROW))
	vitals.refill()

	if notice != null:
		notice.forget_levels()


func value_of(row: String) -> int:
	return _rows[row][0].call()


func refresh() -> void:
	for row in _values:
		_values[row].show_amount(value_of(row))


## Esc closes the open panel before the options menu sees it: opened over the panel, the menu took
## the mouse back on closing and left the panel without a pointer.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey

	if is_open() and event.is_action_pressed(LevelUpNotice.CLOSE_ACTION):
		get_viewport().set_input_as_handled()
		set_open(false)

	if key != null and key.pressed and not key.echo and key.physical_keycode in TOGGLE_KEYS:
		get_viewport().set_input_as_handled()
		set_open(not is_open())


## Up: real level-ups (XP), so the badge, the point and the coins come as in play. Down: the number
## and what the level gave (HeroLevel) go back; points and coins stay.
func _step_level(n: int) -> void:
	for _level in clampi(n, 0, maxi(0, HeroAttributes.MAX_LEVEL - combat.level)):
		combat.earn_xp(combat.xp_needed() - combat.xp)

	combat.set_level(maxi(1, combat.level + mini(n, 0)))

	# XP of the higher level would jump several levels back up on the next kill.
	if combat.xp >= combat.xp_needed():
		combat.xp = 0.0


func _step_points(n: int) -> void:
	var notice: LevelUpNotice = get_parent().get_node_or_null(^"LevelUpNotice")

	combat.unspent_points = maxi(0, combat.unspent_points + n)

	if notice != null and notice.point_rows().points_left() < 0:
		notice.point_rows().undo()


func _step_coins(n: int) -> void:
	inventory.add_coins(maxi(n, -inventory.coins))


## Sets the attribute; a bar's maximum follows, as if every point had been put by hand.
func _step_attribute(n: int, stat: HeroAttributes.Stat) -> void:
	var notice: LevelUpNotice = get_parent().get_node_or_null(^"LevelUpNotice")

	combat.attributes.set_level(stat, combat.attributes.level_of(stat) + n, vitals)

	# A plan that now passes the top would leave the level panel's Confirm dead.
	if notice != null and not combat.attributes.can_raise(stat, notice.point_rows().planned(stat)):
		notice.point_rows().undo()


func _build() -> void:
	var list: VBoxContainer = VBoxContainer.new()
	var refill: Button = _button("Refill bars", vitals.refill)
	var unlock: Button = _button("Unlock all (spells, items, map)", unlock_all)

	# A click beside the open panel must not reach the game (the camera takes the mouse back).
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.color = Color.TRANSPARENT
	add_child(_blocker)
	_panel.position = PANEL_RECT.position
	_panel.size = PANEL_RECT.size
	_panel.add_theme_stylebox_override(&"panel", InventoryStyle.box(PANEL_BACK, 12))
	add_child(_panel)
	list.position = Vector2(20.0, 14.0)
	list.size = PANEL_RECT.size - Vector2(40.0, 28.0)
	_panel.add_child(list)
	list.add_child(
		InventoryStyle.label(
			"%s   (F1 to close, Shift ×%d)" % [TITLE, SHIFT_STEP], 22, TITLE_INK, 900
		)
	)

	for row in _rows:
		list.add_child(_row(row))

	list.add_child(_everything_row())
	refill.custom_minimum_size.y = ROW_HEIGHT
	list.add_child(refill)
	unlock.custom_minimum_size.y = ROW_HEIGHT
	list.add_child(unlock)
	_god = _button("", func() -> void: set_god_mode(not vitals.god_mode))
	_god.custom_minimum_size.y = ROW_HEIGHT
	list.add_child(_god)
	set_god_mode(vitals.god_mode)


func _everything_row() -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()

	line.custom_minimum_size.y = ROW_HEIGHT
	line.add_child(_button("Max everything", set_everything.bind(true)))
	line.add_child(_button("Min everything", set_everything.bind(false)))

	for button: Node in line.get_children():
		(button as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL

	return line


func _row(row: String) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	var name_label: Label = InventoryStyle.label(row, TEXT_SIZE, PANEL_TEXT, 700)

	line.custom_minimum_size.y = ROW_HEIGHT
	name_label.custom_minimum_size.x = 170.0
	_values[row] = _field(row)
	line.add_child(name_label)
	line.add_child(_step_button("−", row, -1))
	line.add_child(_values[row])
	line.add_child(_step_button("+", row, 1))

	return line


func _field(row: String) -> NumberField:
	var field: NumberField = NumberField.new(TOP_BY_ROW.get(row, HeroAttributes.MAX_LEVEL))

	field.custom_minimum_size = Vector2(110.0, 36.0)
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	field.add_theme_font_override(&"font", InventoryStyle.font(900))
	field.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	field.add_theme_color_override(&"font_color", PANEL_TEXT)
	field.add_theme_stylebox_override(&"normal", InventoryStyle.box(FIELD_BACK, 6))
	field.add_theme_stylebox_override(&"focus", InventoryStyle.box(FIELD_TYPING, 6))
	field.chosen.connect(func(amount: int) -> void: step(row, amount - value_of(row)))

	return field


## Steps at once when pressed, then goes on while it is held.
func _step_button(text: String, row: String, sign: int) -> Button:
	var button: Button = _button(text, Callable())

	button.button_down.connect(_hold_step.bind(_press_step.bind(row, sign)))
	button.button_up.connect(_hold.stop)

	return button


func _hold_step(held_step: Callable) -> void:
	_held_step = held_step
	_repeat_step(HOLD_DELAY_SECONDS)


func _repeat_step(next_in_seconds: float) -> void:
	_held_step.call()
	_hold.start(next_in_seconds)


func _press_step(row: String, sign: int) -> void:
	var unit: int = COINS_STEP if row == COINS_ROW else 1

	step(row, sign * unit * (SHIFT_STEP if Input.is_key_pressed(KEY_SHIFT) else 1))


func _button(text: String, on_press: Callable) -> Button:
	var button: Button = Button.new()

	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(44.0, 36.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override(&"font", InventoryStyle.font(900))
	button.add_theme_font_size_override(&"font_size", TEXT_SIZE)

	if on_press.is_valid():
		button.pressed.connect(func() -> void: on_press.call())

	return button
