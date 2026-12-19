class_name HeroDoll
extends Control
## The middle of the inventory: the hero seen from the front, sharp, with the seven places of the
## body around him (as Witcher 3, Diablo 4 and Dragon's Dogma 2 put the figure in the middle):
## head, body, hands and legs on his left, the weapon, the shield and the cloak on his right. Each
## place shows the piece worn there (its icon on the rarity colour) or its own name when empty.
## Clicking a place opens the piece's tab with it chosen. Under the figure, defense and load.
## The figure is the real hero in the world: a second camera in front of him, in the same world
## (outfit changes show at once). Without a body to look at (a bag in a test) the frame is empty.

signal item_chosen(item: StringName)

const DOLL_RECT: Rect2 = Rect2(850.0, 130.0, 420.0, 830.0)
const TILE_SIZE: float = 96.0
const TILE_LABEL_HEIGHT: float = 26.0
## Tile tops (from DOLL_RECT's top) on each side; the left one has four places, the right three.
const LEFT_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.HEAD, ItemCatalog.Slot.BODY, ItemCatalog.Slot.HANDS, ItemCatalog.Slot.LEGS
]
const RIGHT_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND, ItemCatalog.Slot.CLOAK
]
const LEFT_TOP: float = 10.0
const RIGHT_TOP: float = 100.0
const SLOT_STEP: float = 150.0
const FIGURE_RECT: Rect2 = Rect2(110.0, 20.0, 200.0, 640.0)
const PLATE_RADIUS: int = 18
## The portrait camera: this far in front of the hero, at this height, looking at his middle.
const CAMERA_DISTANCE: float = 4.2
const CAMERA_HEIGHT: float = 1.1
const LOOK_HEIGHT: float = 0.92
const CAMERA_FOV_DEGREES: float = 30.0
const SUMMARY_TOP: float = 690.0
const LOAD_NAMES: Dictionary[bool, String] = {false: "Light", true: "Heavy"}

var _icons: ItemIcons
var _tiles: Control = Control.new()
var _figure: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _summary: Label = InventoryStyle.label("", 24, InventoryStyle.BEIGE, 800)


func _init(icons: ItemIcons) -> void:
	_icons = icons


func _ready() -> void:
	var frame: SubViewportContainer = SubViewportContainer.new()
	var mask: Panel = Panel.new()
	var plate: Panel = Panel.new()
	var plate_style: StyleBoxFlat = InventoryStyle.box(Color.TRANSPARENT, PLATE_RADIUS)

	position = DOLL_RECT.position
	size = DOLL_RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate_style.border_color = Color(InventoryStyle.BEIGE, 0.35)
	plate_style.set_border_width_all(2)
	plate.add_theme_stylebox_override(&"panel", plate_style)
	plate.position = FIGURE_RECT.position
	plate.size = FIGURE_RECT.size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_figure.size = Vector2i(FIGURE_RECT.size)
	_figure.transparent_bg = false
	_figure.msaa_3d = Viewport.MSAA_4X
	_camera.fov = CAMERA_FOV_DEGREES
	_figure.add_child(_camera)
	frame.stretch = true
	frame.size = FIGURE_RECT.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_figure)
	# The world behind the hero keeps the plate's round corners.
	mask.add_theme_stylebox_override(&"panel", InventoryStyle.box(Color.WHITE, PLATE_RADIUS))
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.position = FIGURE_RECT.position
	mask.size = FIGURE_RECT.size
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(frame)
	add_child(mask)
	add_child(plate)
	add_child(_tiles)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.position = Vector2(0.0, SUMMARY_TOP)
	_summary.size = Vector2(DOLL_RECT.size.x, 70.0)
	add_child(_summary)


## Fills the places with what inventory wears and points the camera at the body that carries it.
func show_inventory(inventory: Inventory) -> void:
	for tile in _tiles.get_children():
		_tiles.remove_child(tile)
		tile.queue_free()

	for index in LEFT_SLOTS.size():
		_add_tile(LEFT_SLOTS[index], inventory, Vector2(0.0, LEFT_TOP + SLOT_STEP * index))

	for index in RIGHT_SLOTS.size():
		var left: float = DOLL_RECT.size.x - TILE_SIZE

		_add_tile(RIGHT_SLOTS[index], inventory, Vector2(left, RIGHT_TOP + SLOT_STEP * index))

	_summary.text = summary_text(inventory)
	_aim_at(inventory.get_parent() as Node3D)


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


func _aim_at(body: Node3D) -> void:
	var model: Node3D = body.get_node_or_null(^"CharacterModel") as Node3D if body != null else null

	_camera.current = model != null

	if model == null:
		return

	var feet: Vector3 = model.global_position
	var front: Vector3 = Vector3(model.global_basis.z.x, 0.0, model.global_basis.z.z).normalized()

	_figure.world_3d = model.get_world_3d()
	_camera.global_position = feet + front * CAMERA_DISTANCE + Vector3.UP * CAMERA_HEIGHT
	_camera.look_at(feet + Vector3.UP * LOOK_HEIGHT)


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
