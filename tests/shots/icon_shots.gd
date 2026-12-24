extends Control
## The bag's cards of the items given, side by side and enlarged, to compare an item before and
## after at the size and in the light the player sees it. Arguments (after --): --shot-out=<png>,
## --items=<id,id...> (none: every item that is neither a weapon nor a piece of clothing),
## [--columns=6], [--zoom=2.0].

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const BACKDROP: Color = Color("2b3340")
const GAP: float = 12.0
const SETTLE_FRAMES: int = 4

var _icons: ItemIcons = ItemIcons.new()


func _ready() -> void:
	var backdrop: ColorRect = ColorRect.new()

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	backdrop.color = BACKDROP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	add_child(_icons)
	_lay_out(_items())
	_save.call_deferred()


func _items() -> Array:
	var wanted: String = _argument("--items=", "")
	var known: Array = ItemCatalog.ITEMS.keys() + GatheredItems.ITEMS.keys() + Jewels.ITEMS.keys()

	if not wanted.is_empty():
		return Array(wanted.split(",")).map(func(item: String) -> StringName: return item)

	return known.filter(
		func(item: StringName) -> bool: return "/items/" in ItemCatalog.info(item)["model"]
	)


func _lay_out(items: Array) -> void:
	var columns: int = _argument("--columns=", "6").to_int()
	var zoom: float = _argument("--zoom=", "2.0").to_float()
	var step: Vector2 = ItemCard.CARD_SIZE * zoom + Vector2.ONE * GAP

	for index in items.size():
		var card: ItemCard = ItemCard.new(items[index], 1, _icons.icon_for(items[index]))

		add_child(card)
		card.scale = Vector2.ONE * zoom
		@warning_ignore("integer_division")
		card.position = Vector2(index % columns, index / columns) * step + Vector2.ONE * GAP


func _save() -> void:
	while _icons.is_busy():
		await get_tree().process_frame

	for _frame in SETTLE_FRAMES:
		await RenderingServer.frame_post_draw

	get_viewport().get_texture().get_image().save_png(_argument("--shot-out=", "user://icons.png"))
	print("SHOT icons")
	get_tree().quit()


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return fallback
