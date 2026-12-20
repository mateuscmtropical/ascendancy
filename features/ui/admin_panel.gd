class_name AdminPanel
extends CanvasLayer
## The admin (GM) panel for testing: sets the hero's level, points, attributes and coins at will,
## and refills the bars. The owner, 15/12: "um menu do admin/gm pra eu poder mudar meus status a
## vontade". References: the Skyrim/Fallout console (the key at the top left, under Esc, and
## player.setav to set an attribute) and the debug menus of Nintendo/FromSoftware builds (a plain
## list of values with − and +), and their god mode (tgm: no damage, nothing spent). Shift + a
## button steps by SHIFT_STEP. "Unlock all" is Skyrim's player.additem and tmm 1 (every map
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
## How many of each thing that is eaten or drunk the unlock gives.
const CONSUMABLE_PILE: int = 20
const PANEL_RECT: Rect2 = Rect2(40.0, 140.0, 430.0, 590.0)
const ROW_HEIGHT: float = 44.0
const TEXT_SIZE: int = 22
const TITLE: String = "Admin"
const LEVEL_ROW: String = "Level"
const POINTS_ROW: String = "Points"
const COINS_ROW: String = "Coins"
const PANEL_BACK: Color = Color(0.11, 0.13, 0.19, 0.94)
const PANEL_TEXT: Color = Color("ece5d8")
const TITLE_INK: Color = Color("e8b64c")
const GOD_TEXT: String = "God mode (tgm): %s"

@export var combat: PlayerCombat
@export var vitals: Vitals
@export var inventory: Inventory
@export var world_map: WorldMapScreen

var _panel: Panel = Panel.new()
var _blocker: ColorRect = ColorRect.new()
var _values: Dictionary[String, Label] = {}
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
## Row name → [what it shows, what a step of n does].
var _rows: Dictionary[String, Array] = {}
var _god: Button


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
	_panel.visible = false
	_blocker.visible = false
	set_process_input(OS.is_debug_build())


func is_open() -> bool:
	return _panel.visible


func set_open(should_open: bool) -> void:
	if should_open == is_open():
		return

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
	var items: Array = ItemCatalog.ITEMS.keys() + GatheredItems.ITEMS.keys()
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


func value_of(row: String) -> int:
	return _rows[row][0].call()


func refresh() -> void:
	for row in _values:
		_values[row].text = str(value_of(row))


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


## Up: real level-ups (XP), so the badge, the point and the coins come as in play. Down: only the
## number goes back.
func _step_level(n: int) -> void:
	for _level in maxi(n, 0):
		combat.earn_xp(combat.xp_needed() - combat.xp)

	combat.level = maxi(1, combat.level + mini(n, 0))


func _step_points(n: int) -> void:
	var notice: LevelUpNotice = get_parent().get_node_or_null(^"LevelUpNotice")

	combat.unspent_points = maxi(0, combat.unspent_points + n)

	if notice != null and notice.point_rows().points_left() < 0:
		notice.point_rows().undo()


func _step_coins(n: int) -> void:
	inventory.add_coins(maxi(n * COINS_STEP, -inventory.coins))


## Sets the attribute; a bar's maximum follows, as if every point had been put by hand
## (PlayerCombat.POINT_GROWTH on the starting maximum).
func _step_attribute(n: int, stat: HeroAttributes.Stat) -> void:
	var level: int = combat.attributes.set_level(stat, combat.attributes.level_of(stat) + n)
	var notice: LevelUpNotice = get_parent().get_node_or_null(^"LevelUpNotice")

	# A plan that now passes the top would leave the level panel's Confirm dead.
	if notice != null and not combat.attributes.can_raise(stat, notice.point_rows().planned(stat)):
		notice.point_rows().undo()

	if not HeroAttributes.POOL_BY_STAT.has(stat):
		return

	var pool: Vitals.Pool = HeroAttributes.POOL_BY_STAT[stat]
	var target: float = LevelPointRows.grown(
		PlayerCombat.MAX_BY_POOL[pool], level - HeroAttributes.START_LEVEL
	)

	vitals.scale_maximum(pool, target / vitals.max_by_pool[pool])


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

	refill.custom_minimum_size.y = ROW_HEIGHT
	list.add_child(refill)
	unlock.custom_minimum_size.y = ROW_HEIGHT
	list.add_child(unlock)
	_god = _button("", func() -> void: set_god_mode(not vitals.god_mode))
	_god.custom_minimum_size.y = ROW_HEIGHT
	list.add_child(_god)
	set_god_mode(vitals.god_mode)


func _row(row: String) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	var name_label: Label = InventoryStyle.label(row, TEXT_SIZE, PANEL_TEXT, 700)

	line.custom_minimum_size.y = ROW_HEIGHT
	name_label.custom_minimum_size.x = 170.0
	_values[row] = InventoryStyle.label("", TEXT_SIZE, PANEL_TEXT, 900)
	_values[row].custom_minimum_size.x = 90.0
	_values[row].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(name_label)
	line.add_child(_values[row])
	line.add_child(_button("−", _press_step.bind(row, -1)))
	line.add_child(_button("+", _press_step.bind(row, 1)))

	return line


func _press_step(row: String, sign: int) -> void:
	step(row, sign * (SHIFT_STEP if Input.is_key_pressed(KEY_SHIFT) else 1))


func _button(text: String, on_press: Callable) -> Button:
	var button: Button = Button.new()

	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(44.0, 36.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override(&"font", InventoryStyle.font(900))
	button.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	button.pressed.connect(func() -> void: on_press.call())

	return button
