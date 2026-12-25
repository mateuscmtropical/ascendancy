class_name HeroDoll
extends Control
## The middle of the inventory: the hero's own figure (HeroStage), which dresses as things are
## equipped, with the eight places of the body around him (as Witcher 3, Diablo 4 and Dragon's
## Dogma 2 put the figure in the middle): head, body, hands and legs on the left of the plate, the
## right hand, the left hand, the necklace and the ring on the right. Each place carries its name
## and the piece worn there (its icon on the rarity colour), or nothing. Clicking a place, empty or
## not, asks the bag for what goes in it (as Elden Ring does), and it stays lit while the bag shows
## only that; the arrows reach the places from the grid. A drag on the figure turns him. Under him,
## what everything he wears adds up to (HeroTotals).

signal place_chosen(place: ItemCatalog.Slot)

const DOLL_RECT: Rect2 = Rect2(700.0, 130.0, 560.0, 860.0)
const TILE_SIZE: float = 96.0
const TILE_LABEL_HEIGHT: float = 26.0
## Tile tops (from DOLL_RECT's top) on each side, four places on each.
const LEFT_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.HEAD, ItemCatalog.Slot.BODY, ItemCatalog.Slot.HANDS, ItemCatalog.Slot.LEGS
]
const RIGHT_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.MAIN_HAND,
	ItemCatalog.Slot.OFF_HAND,
	ItemCatalog.Slot.NECKLACE,
	ItemCatalog.Slot.RING,
]
const TILE_MARGIN: float = 20.0
const TILE_TOP: float = 24.0
const SLOT_STEP: float = 150.0
const FIGURE_RECT: Rect2 = Rect2(2.0, 2.0, 556.0, 700.0)
const PLATE_RADIUS: int = 18
## The light on the wall behind the figure: warm in the middle, gone before the plate's edge.
const GLOW: Color = Color(0.83, 0.74, 0.56, 0.34)
const TURN_HINT: String = "Drag to turn"
const HINT_TOP: float = 704.0
const TOTALS_POSITION: Vector2 = Vector2(30.0, 746.0)
## An empty place is solid too: what the figure holds goes behind it, never across its name.
const EMPTY_PLACE: Color = Color("2b3244")
const LIT: Color = InventoryStyle.COIN_GOLD
const FRAME_REACH: float = 4.0
const POINTED_ALPHA: float = 0.45

static var _focus_style: StyleBoxEmpty
static var _empty_style: StyleBoxFlat
static var _worn_style: StyleBoxFlat
static var _frame_style: StyleBoxFlat

var _icons: ItemIcons
var _tiles: Control = Control.new()
var _stage: HeroStage = HeroStage.new()
var _totals: HeroTotals = HeroTotals.new()
var _slot_cells: Dictionary[ItemCatalog.Slot, Control] = {}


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
	_build_tiles()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0.0, HINT_TOP)
	hint.size = Vector2(DOLL_RECT.size.x, 28.0)
	add_child(hint)
	_totals.position = TOTALS_POSITION
	add_child(_totals)


## Fills the places with what inventory wears, lights lit_place (NONE for no place) and dresses the
## figure as the body that carries it.
func show_inventory(inventory: Inventory, lit_place: ItemCatalog.Slot) -> void:
	for slot in _slot_cells:
		_update_tile(_slot_cells[slot], inventory.equipped_in(slot))

	_light(lit_place)
	_totals.show_inventory(inventory)
	_stage.mirror(
		inventory,
		inventory.get_parent().get_node_or_null(^"CharacterModel"),
		inventory.get_parent().get_node_or_null(^"WeaponHands")
	)


## The place lit (NONE if none is), for the tests.
func lit_place() -> ItemCatalog.Slot:
	for cell in _tiles.get_children():
		if cell.get_meta(&"is_lit", false):
			return cell.name.to_int() as ItemCatalog.Slot

	return ItemCatalog.Slot.NONE


## Gives a place the keyboard (the grid beside it does it with the arrows; this, when it is empty).
func focus_place(place: ItemCatalog.Slot) -> void:
	var cell: Node = _tiles.get_node_or_null(NodePath(str(place)))

	if cell != null:
		(cell.get_child(1) as Button).grab_focus()


## The item shown in a place ("" if empty), for the tests.
func item_in_tile(slot: ItemCatalog.Slot) -> StringName:
	var tile: Node = _tiles.get_node_or_null(NodePath(str(slot)))

	return tile.get_meta(&"item", &"") if tile != null else &""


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


func _build_tiles() -> void:
	_ensure_tile_styles()

	for index in LEFT_SLOTS.size():
		_add_tile(LEFT_SLOTS[index], Vector2(TILE_MARGIN, TILE_TOP + SLOT_STEP * index))

	for index in RIGHT_SLOTS.size():
		var left: float = DOLL_RECT.size.x - TILE_SIZE - TILE_MARGIN

		_add_tile(RIGHT_SLOTS[index], Vector2(left, TILE_TOP + SLOT_STEP * index))


func _add_tile(slot: ItemCatalog.Slot, at: Vector2) -> void:
	var cell: Control = Control.new()
	var tile: Button = Button.new()
	var shade: TextureRect = TextureRect.new()
	var picture: TextureRect = TextureRect.new()
	var name_label: Label = InventoryStyle.label(
		ItemCatalog.SLOT_NAMES[slot], 18, InventoryStyle.BEIGE, 800
	)

	cell.name = str(slot)
	cell.set_meta(&"item", &"")
	cell.position = at
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(-12.0, -6.0)
	name_label.size = Vector2(TILE_SIZE + 24.0, TILE_LABEL_HEIGHT)
	cell.add_child(name_label)
	tile.position = Vector2(0.0, TILE_LABEL_HEIGHT)
	tile.size = Vector2.ONE * TILE_SIZE
	tile.add_theme_stylebox_override(&"focus", _focus_style)

	for state: StringName in [&"normal", &"hover", &"pressed"]:
		tile.add_theme_stylebox_override(state, _empty_style)

	shade.name = &"Shade"
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.visible = false
	tile.add_child(shade)
	picture.name = &"Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.visible = false
	tile.add_child(picture)
	tile.pressed.connect(place_chosen.emit.bind(slot))
	cell.add_child(tile)
	cell.add_child(_frame_of(tile))
	_tiles.add_child(cell)
	_slot_cells[slot] = cell


## Updates a slot tile only when its equipped item changed.
func _update_tile(cell: Control, item: StringName) -> void:
	if cell.get_meta(&"item", &"") == item:
		return

	var tile: Button = cell.get_child(1) as Button
	var shade: TextureRect = tile.get_node(^"Shade") as TextureRect
	var picture: TextureRect = tile.get_node(^"Picture") as TextureRect
	var has_item: bool = not item.is_empty()
	var style: StyleBoxFlat = _worn_style if has_item else _empty_style

	cell.set_meta(&"item", item)
	tile.clip_children = (
		CanvasItem.CLIP_CHILDREN_AND_DRAW if has_item else CanvasItem.CLIP_CHILDREN_DISABLED
	)

	for state: StringName in [&"normal", &"hover", &"pressed"]:
		tile.add_theme_stylebox_override(state, style)

	shade.visible = has_item
	picture.visible = has_item

	if has_item:
		shade.texture = InventoryStyle.gradient(ItemCatalog.info(item)["rarity"])
		picture.texture = _icons.icon_for(item)


## The gold frame round a place: whole when lit, faint under the mouse or with the keyboard on it.
func _frame_of(tile: Button) -> Panel:
	var frame: Panel = Panel.new()

	frame.name = &"Frame"
	frame.add_theme_stylebox_override(&"panel", _frame_style)
	frame.position = tile.position - Vector2.ONE * FRAME_REACH
	frame.size = tile.size + Vector2.ONE * FRAME_REACH * 2.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.mouse_entered.connect(_point_at.bind(frame, true))
	tile.mouse_exited.connect(_point_at.bind(frame, false))
	tile.focus_entered.connect(_point_at.bind(frame, true))
	tile.focus_exited.connect(_point_at.bind(frame, false))

	return frame


static func _ensure_tile_styles() -> void:
	if _focus_style != null:
		return

	_focus_style = StyleBoxEmpty.new()
	_empty_style = InventoryStyle.box(EMPTY_PLACE, 12)
	_empty_style.border_color = Color(InventoryStyle.BEIGE, 0.4)
	_empty_style.set_border_width_all(2)
	_worn_style = InventoryStyle.box(Color.WHITE, 12)
	_worn_style.border_color = Color(1.0, 1.0, 1.0, 0.85)
	_worn_style.set_border_width_all(2)
	_frame_style = InventoryStyle.box(LIT, 15)
	_frame_style.draw_center = false
	_frame_style.border_color = LIT
	_frame_style.set_border_width_all(int(FRAME_REACH))
	_frame_style.shadow_color = Color(LIT, 0.4)
	_frame_style.shadow_size = 12


func _light(place: ItemCatalog.Slot) -> void:
	for cell in _tiles.get_children():
		var is_lit: bool = cell.name == str(place)

		cell.set_meta(&"is_lit", is_lit)
		(cell.get_child(0) as Label).add_theme_color_override(
			&"font_color", LIT if is_lit else InventoryStyle.BEIGE
		)
		_point_at(cell.get_node(^"Frame"), false)


func _point_at(frame: Panel, is_pointed: bool) -> void:
	var rest: float = POINTED_ALPHA if is_pointed else 0.0

	frame.modulate.a = 1.0 if frame.get_parent().get_meta(&"is_lit", false) else rest
