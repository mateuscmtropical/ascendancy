extends GutTest
## Flor se colhe a pé no mundo gerado (WildsFlowerPicker), não cai de nada que se destrói.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const WORLD_SEED: int = 4242

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _picker: WildsFlowerPicker
var _player: PlayerController
var _inventory: Inventory


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	_streamer.load_around(Wilds.find_spawn(_streamer.terrain))
	_player = add_child_autoqfree(PLAYER_SCENE.instantiate())
	_inventory = _player.get_node("Inventory")
	_streamer.focus = _player
	_picker = _breakables.get_node("FlowerPicker")


func test_standing_on_a_flower_offers_it_and_picking_takes_it_for_good() -> void:
	var plant: Dictionary = _flower()
	var coords: Vector2i = plant["view"].chunk.coords

	_player.global_position = _spot(plant)
	_picker.refresh()

	assert_true(
		GatheredItems.FLOWER_BY_KIND.values().has(_picker.target_item()), "o aviso mostra a flor"
	)
	assert_true(_picker.pick())
	assert_eq(_inventory.count_of(GatheredItems.FLOWER_BY_KIND[plant["kind"]]), 1)
	assert_true(_is_hidden(plant), "a flor sai do mundo")
	assert_eq(
		_breakables.damage_of(coords)[Vector2i(plant["key"], plant["index"])],
		WildsBreakables.Damage.GONE,
		"o estrago fica guardado: ela não volta com o pedaço"
	)
	assert_eq(_picker.target_item(), &"", "colhida, o aviso some")


func test_the_interact_key_picks_it() -> void:
	var plant: Dictionary = _flower()
	var press: InputEventAction = InputEventAction.new()

	press.action = &"interact"
	press.pressed = true
	_player.global_position = _spot(plant)
	_picker.refresh()
	_picker._unhandled_input(press)

	assert_eq(_inventory.count_of(GatheredItems.FLOWER_BY_KIND[plant["kind"]]), 1)


func test_nothing_to_pick_far_above_or_riding() -> void:
	var plant: Dictionary = _flower()

	_player.global_position = _spot(plant) + Vector3.UP * (WildsFlowerPicker.PICK_HEIGHT + 5.0)
	_picker.refresh()

	assert_eq(_picker.target_item(), &"", "longe da altura dos pés")
	assert_false(_picker.pick())


func test_the_prompt_names_the_interact_key() -> void:
	var plant: Dictionary = _flower()
	var label: Label3D = _picker.get_child(0)

	_player.global_position = _spot(plant)
	_picker.refresh()

	assert_true(label.visible)
	assert_eq(label.text, InputHints.prompt(&"interact", WildsFlowerPicker.PROMPT_TEXT))


func test_breaking_flowers_with_a_blow_gives_none() -> void:
	var plant: Dictionary = _flower()
	var strike: Impact = Impact.new(_spot(plant) + Vector3.UP, Vector3.RIGHT, 3.0, 200.0)

	_breakables.take_world_impact(strike, _player)
	_breakables.flush_jobs()

	for item in GatheredItems.FLOWER_BY_KIND.values():
		assert_eq(_inventory.count_of(item), 0)


func test_refresh_finds_flowers_without_building_the_whole_chunk_index() -> void:
	var plant: Dictionary = _flower()

	assert_true(_breakables._index_by_chunk.is_empty())

	_player.global_position = _spot(plant)
	_picker.refresh()

	assert_true(GatheredItems.FLOWER_BY_KIND.values().has(_picker.target_item()), "achou a flor")
	assert_true(_breakables._index_by_chunk.is_empty(), "não indexou a relva do pedaço inteiro")


func _flower() -> Dictionary:
	for view: WildsChunkView in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		for key: int in view.chunk.flora:
			if _is_flower_group(view, key):
				return {"view": view, "key": key, "index": 0, "kind": WildsFlora.kind_of(key)}

	return {}


func _is_flower_group(view: WildsChunkView, key: int) -> bool:
	return (
		GatheredItems.FLOWER_BY_KIND.has(WildsFlora.kind_of(key))
		and view.chunk.flora[key].size() > 0
	)


func _spot(plant: Dictionary) -> Vector3:
	var view: WildsChunkView = plant["view"]

	return view.chunk.origin() + view.content().base_transform(plant["key"], plant["index"]).origin


func _is_hidden(plant: Dictionary) -> bool:
	var view: WildsChunkView = plant["view"]
	var content: WildsChunkContent = view.content()
	var group: MultiMeshInstance3D = content.groups_of(plant["key"])[0]

	return content.placed_transform(group, plant["index"]).basis == WildsChunkContent.NOTHING.basis
