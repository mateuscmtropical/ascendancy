class_name HeroDoll
extends Control
## The middle of the inventory: the hero's own figure (HeroStage), which dresses as things are
## equipped, with the seven places of the body around him (as Witcher 3, Diablo 4 and Dragon's
## Dogma 2 put the figure in the middle): head, body, hands and legs on his left, the weapon, the
## shield and the cloak on his right. Each place shows the piece worn there (its icon on the rarity
## colour) or its own name when empty. Clicking a place opens the piece's tab with it chosen; a drag
## on the figure turns him. Under him, defense and load.

signal item_chosen(item: StringName)

const DOLL_RECT: Rect2 = Rect2(700.0, 130.0, 560.0, 860.0)
const TILE_SIZE: float = 96.0
const TILE_LABEL_HEIGHT: float = 26.0
## Tile tops (from DOLL_RECT's top) on each side; the left one has four places, the right three.
const LEFT_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.HEAD, ItemCatalog.Slot.BODY, ItemCatalog.Slot.HANDS, ItemCatalog.Slot.LEGS
]
const RIGHT_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND, ItemCatalog.Slot.CLOAK
]
const TILE_MARGIN: float = 20.0
const LEFT_TOP: float = 24.0
const RIGHT_TOP: float = 100.0
const SLOT_STEP: float = 150.0
const FIGURE_RECT: Rect2 = Rect2(2.0, 2.0, 556.0, 720.0)
const PLATE_RADIUS: int = 18
## The light on the wall behind the figure: warm in the middle, gone before the plate's edge.
const GLOW: Color = Color(0.83, 0.74, 0.56, 0.34)
const TURN_HINT: String = "Drag to turn"
const HINT_TOP: float = 726.0
const SUMMARY_TOP: float = 766.0
const LOAD_NAMES: Dictionary[bool, String] = {false: "Light", true: "Heavy"}

var _icons: ItemIcons
var _tiles: Control = Control.new()
var _stage: HeroStage = HeroStage.new()
var _summary: Label = InventoryStyle.label("", 24, InventoryStyle.BEIGE, 800)


func _init(icons: ItemIcons) -> void:
	_icons = icons


func _ready() -> void:
	var plate: Panel = Panel.new()
	var plate_style: StyleBoxFlat = InventoryStyle.box(InventoryStyle.NIGHT, PLATE_RADIUS)
	var hint: Label = InventoryStyle.label(TURN_HINT, 18, Color(InventoryStyle.BEIGE, 0.6))

	position = DOLL_RECT.position
	size = DOLL_RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate_style.border_color = Color(InventoryStyle.BEIGE, 0.35)
	plate_style.set_border_width_all(2)
	plate.add_theme_stylebox_override(&"panel", plate_style)
	plate.size = DOLL_RECT.size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	add_child(_glow())
	_stage.position = FIGURE_RECT.position
	_stage.size = FIGURE_RECT.size
	add_child(_stage)
	add_child(_tiles)
	_add_line(hint, HINT_TOP, 28.0)
	_add_line(_summary, SUMMARY_TOP, 70.0)


## Fills the places with what inventory wears and dresses the figure as the body that carries it.
func show_inventory(inventory: Inventory) -> void:
	for tile in _tiles.get_children():
		_tiles.remove_child(tile)
		tile.queue_free()

	for index in LEFT_SLOTS.size():
		_add_tile(LEFT_SLOTS[index], inventory, Vector2(TILE_MARGIN, LEFT_TOP + SLOT_STEP * index))

	for index in RIGHT_SLOTS.size():
		var left: float = DOLL_RECT.size.x - TILE_SIZE - TILE_MARGIN

		_add_tile(RIGHT_SLOTS[index], inventory, Vector2(left, RIGHT_TOP + SLOT_STEP * index))

	_summary.text = summary_text(inventory)
	_stage.mirror(inventory, inventory.get_parent().get_node_or_null(^"CharacterModel"))


## The two lines under the figure: "Defense 20" and "Load 15 / 30 (Light)".
static func summary_text(inventory: Inventory) -> String:
	var load: float = inventory.total_stat(ItemCatalog.Stat.WEIGHT)

	return (
		"Defense  %d\nLoad  %d / %d  (%s)"
		% [
			inventory.total_stat(ItemCatalog.Stat.DEFENSE),
			load,
			PlayerOutfit.LOAD_LIMIT,
			LOAD_NAMES[PlayerOutfit.is_heavy(load)],
		]
	)


## The item shown in a place ("" if empty), for the tests.
func item_in_tile(slot: ItemCatalog.Slot) -> StringName:
	var tile: Node = _tiles.get_node_or_null(NodePath(str(slot)))

	return tile.get_meta(&"item", &"") if tile != null else &""


## A centred line of words across the plate.
func _add_line(line: Label, top: float, height: float) -> void:
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.position = Vector2(0.0, top)
	line.size = Vector2(DOLL_RECT.size.x, height)
	add_child(line)


func _glow() -> TextureRect:
	var glow: TextureRect = TextureRect.new()
	var light: GradientTexture2D = GradientTexture2D.new()

	light.gradient = Gradient.new()
	light.gradient.set_color(0, GLOW)
	light.gradient.set_color(1, Color(GLOW, 0.0))
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.45)
	light.fill_to = Vector2(1.0, 0.45)
	light.width = 256
	light.height = 256
	glow.texture = light
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.position = FIGURE_RECT.position
	glow.size = FIGURE_RECT.size
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE

	return glow


func _add_tile(slot: ItemCatalog.Slot, inventory: Inventory, at: Vector2) -> void:
	var item: StringName = inventory.equipped_in(slot)
	var cell: Control = Control.new()
	var tile: Button = Button.new()
	var name_label: Label = InventoryStyle.label(
		ItemCatalog.SLOT_NAMES[slot], 18, InventoryStyle.BEIGE, 800
	)
	var empty_style: StyleBoxFlat = InventoryStyle.box(Color(1.0, 1.0, 1.0, 0.08), 12)

	cell.name = str(slot)
	cell.set_meta(&"item", item)
	cell.position = at
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(-12.0, 0.0)
	name_label.size = Vector2(TILE_SIZE + 24.0, TILE_LABEL_HEIGHT)
	cell.add_child(name_label)
	tile.position = Vector2(0.0, TILE_LABEL_HEIGHT)
	tile.size = Vector2.ONE * TILE_SIZE
	tile.focus_mode = Control.FOCUS_NONE
	empty_style.border_color = Color(InventoryStyle.BEIGE, 0.4)
	empty_style.set_border_width_all(2)

	for state: StringName in [&"normal", &"hover", &"pressed"]:
		tile.add_theme_stylebox_override(state, empty_style)

	if not item.is_empty():
		_dress_tile(tile, item)

	cell.add_child(tile)
	_tiles.add_child(cell)


## A worn piece: its rarity colour behind its icon, and a click opens it.
func _dress_tile(tile: Button, item: StringName) -> void:
	var shade: TextureRect = TextureRect.new()
	var picture: TextureRect = TextureRect.new()
	var worn_style: StyleBoxFlat = InventoryStyle.box(Color.WHITE, 12)

	worn_style.border_color = Color(1.0, 1.0, 1.0, 0.85)
	worn_style.set_border_width_all(2)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		tile.add_theme_stylebox_override(state, worn_style)

	tile.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	shade.texture = InventoryStyle.gradient(ItemCatalog.info(item)["rarity"])
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(shade)
	picture.texture = _icons.icon_for(item)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(picture)
	tile.pressed.connect(func() -> void: item_chosen.emit(item))
