extends GutTest
## A espada do jogador racha árvore do mundo gerado aos poucos (WildsChopping) e o que ele destrói
## rende madeira e pedra (WildsHarvest). Magia, soco e golpe de outro não mexem nisso.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const WORLD_SEED: int = 4242
const SWORD_ENERGY: float = 100.0

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _player: PlayerController
var _inventory: Inventory


func before_each() -> void:
	var spawn: Vector3

	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(spawn)
	_player = add_child_autoqfree(PLAYER_SCENE.instantiate())
	_inventory = _player.get_node("Inventory")


func test_a_sword_slash_marks_the_impact_as_edged_and_a_punch_does_not() -> void:
	var fighter: UnarmedFighter = autofree(UnarmedFighter.new())
	var slash: Impact
	var punch: Impact

	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	slash = fighter.impact_of(UnarmedFighter.Move.SLASH_DIAGONAL, Vector3.ZERO, Vector3.FORWARD)
	fighter.cancel()
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	punch = fighter.impact_of(UnarmedFighter.Move.JAB, Vector3.ZERO, Vector3.FORWARD)

	assert_true(slash.is_edged)
	assert_false(punch.is_edged)


func test_one_slash_does_not_fell_a_tree_but_four_do() -> void:
	var plant: Dictionary = _tree()

	_chop(plant, 3)

	assert_eq(_damage_of(plant), -1, "três golpes ainda não bastam")

	_chop(plant, 1)

	assert_eq(_damage_of(plant), WildsBreakables.Damage.STUMP, "o quarto quebra no toco")
	assert_true(_is_hidden(plant), "a árvore sai do MultiMesh")


func test_a_felled_tree_gives_wood_to_the_player() -> void:
	var plant: Dictionary = _tree()

	_chop(plant, 4)

	assert_between(_inventory.count_of(&"wood"), 2, WildsHarvest.MAX_PER_STRIKE)


func test_slashes_that_miss_add_nothing() -> void:
	var plant: Dictionary = _tree()
	var far: Vector3 = _spot(plant) + Vector3(20.0, 1.0, 0.0)

	for hit in 6:
		_slash(far)

	assert_eq(_damage_of(plant), -1)


func test_punches_and_other_people_never_chop() -> void:
	var plant: Dictionary = _tree()
	var other: Node3D = add_child_autoqfree(Node3D.new())
	var punch: Impact = _slash_at(_spot(plant))

	punch.is_edged = false

	for hit in 8:
		_breakables.take_world_impact(punch, _player)
		_breakables.take_world_impact(_slash_at(_spot(plant)), other)

	_breakables.flush_jobs()

	assert_eq(_damage_of(plant), -1)
	assert_eq(_inventory.count_of(&"wood"), 0)


func test_the_cuts_are_forgotten_when_the_chunk_leaves_and_on_restore() -> void:
	var chopping: WildsChopping = WildsChopping.new(WildsFloraDamage.new(), Callable(), Callable())
	var chunk: Vector2i = Vector2i(2, 3)
	var plant: Vector2i = Vector2i(5, 7)

	chopping.add(chunk, plant, 120.0)
	chopping.add(chunk, plant, 80.0)

	assert_eq(chopping.total_of(chunk, plant), 200.0)

	chopping.forget_chunk(chunk)

	assert_eq(chopping.total_of(chunk, plant), 0.0, "o pedaço que volta tem a árvore inteira")

	chopping.add(chunk, plant, 50.0)
	chopping.clear()

	assert_eq(chopping.total_of(chunk, plant), 0.0)


func test_a_player_strike_that_shatters_a_rock_gives_stone() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.STONE)
	var spot: Vector3 = _spot(plant) + Vector3.UP * WildsBreakables.STRIKE_HEIGHT

	_breakables.take_world_impact(
		Impact.new(spot + Vector3.LEFT, Vector3.RIGHT, 4.0, 900.0), _player
	)
	_breakables.flush_jobs()

	assert_between(_inventory.count_of(&"stone"), 1, WildsHarvest.MAX_PER_STRIKE)


func test_a_strike_from_anyone_else_gives_nothing() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.STONE)
	var spot: Vector3 = _spot(plant) + Vector3.UP * WildsBreakables.STRIKE_HEIGHT
	var other: Node3D = add_child_autoqfree(Node3D.new())

	_breakables.take_world_impact(Impact.new(spot + Vector3.LEFT, Vector3.RIGHT, 4.0, 900.0), other)
	_breakables.flush_jobs()

	assert_eq(_inventory.count_of(&"stone"), 0)
	assert_eq(_damage_of(plant), WildsBreakables.Damage.GONE, "a pedra quebrou do mesmo jeito")


func test_one_strike_gives_at_most_twenty_of_each_item_in_one_notice() -> void:
	var harvest: WildsHarvest = WildsHarvest.new()
	var hit: WildsFloraHit = WildsFloraHit.new(Impact.new(Vector3.ZERO, Vector3.UP, 1.0, 1.0), 0.0)
	var picked: Array = []
	var placed: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * 3.0), Vector3.ZERO)

	hit.is_by_player = true
	_inventory.item_picked_up.connect(
		func(item: StringName, count: int) -> void: picked.append([item, count])
	)

	for tree in 30:
		harvest.add(WildsFlora.Kind.PINE_FULL, placed, hit)

	harvest.flush(get_tree())

	assert_eq(picked, [[&"wood", WildsHarvest.MAX_PER_STRIKE]])


func test_a_bush_or_grass_gives_nothing() -> void:
	var harvest: WildsHarvest = WildsHarvest.new()
	var hit: WildsFloraHit = WildsFloraHit.new(Impact.new(Vector3.ZERO, Vector3.UP, 1.0, 1.0), 0.0)

	hit.is_by_player = true
	harvest.add(WildsFlora.Kind.BUSH, Transform3D.IDENTITY, hit)
	harvest.add(WildsFlora.Kind.FLOWER_SMALL, Transform3D.IDENTITY, hit)

	assert_true(harvest.is_empty())


func test_small_melee_hits_skip_threaded_sweeps_and_chunk_indexing() -> void:
	var tree: Dictionary = _tree()
	var grass: Dictionary = _plant_of(WildsFloraBreaker.Sort.LOW)
	var sweeps_before: int = _breakables.sweep_count()
	var punch: Impact = Impact.new(_spot(tree) + Vector3.UP, Vector3.RIGHT, 0.5, 30.0)
	var low_slash: Impact = Impact.new(
		_spot(grass) + Vector3.UP * 0.4, Vector3.RIGHT, 0.85, SWORD_ENERGY
	)

	low_slash.is_edged = true
	_breakables.take_world_impact(punch, _player)
	_breakables.flush_jobs()
	_chop(tree, 4)
	_breakables.take_world_impact(low_slash, _player)
	_breakables.flush_jobs()

	assert_eq(_breakables.sweep_count(), sweeps_before, "nenhum WildsFloraSweep em golpe pequeno")
	assert_true(_breakables._index_by_chunk.is_empty(), "nem indexou o pedaço todo")
	assert_eq(_damage_of(tree), WildsBreakables.Damage.STUMP, "árvore ainda cai no quarto golpe")
	assert_eq(_damage_of(grass), WildsBreakables.Damage.GONE, "relva ainda some no corte baixo")


func _chop(plant: Dictionary, slashes: int) -> void:
	for slash in slashes:
		_slash(_spot(plant))


func _slash(foot: Vector3) -> void:
	_breakables.take_world_impact(_slash_at(foot), _player)
	_breakables.flush_jobs()


## Golpe de espada com a ponta no tronco, na altura do peito.
func _slash_at(foot: Vector3) -> Impact:
	var impact: Impact = Impact.new(foot + Vector3.UP, Vector3.RIGHT, 0.85, SWORD_ENERGY)

	impact.is_edged = true

	return impact


func _tree() -> Dictionary:
	return _plant_of(WildsFloraBreaker.Sort.TREE)


func _plant_of(sort: WildsFloraBreaker.Sort) -> Dictionary:
	for view: WildsChunkView in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		var found: Dictionary = _first_in(view, sort)

		if not found.is_empty():
			return found

	return {}


func _first_in(view: WildsChunkView, sort: WildsFloraBreaker.Sort) -> Dictionary:
	var chunk: WildsChunk = view.chunk

	for key: int in chunk.flora:
		if (
			WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) == sort
			and chunk.flora[key].size() > 0
		):
			return {"view": view, "key": key, "index": 0}

	return {}


func _spot(plant: Dictionary) -> Vector3:
	var view: WildsChunkView = plant["view"]

	return view.chunk.origin() + view.content().base_transform(plant["key"], plant["index"]).origin


func _damage_of(plant: Dictionary) -> int:
	var view: WildsChunkView = plant["view"]
	var damage: Dictionary = _breakables.damage_of(view.chunk.coords)

	return damage.get(Vector2i(plant["key"], plant["index"]), -1)


func _is_hidden(plant: Dictionary) -> bool:
	var view: WildsChunkView = plant["view"]
	var content: WildsChunkContent = view.content()
	var group: MultiMeshInstance3D = content.groups_of(plant["key"])[0]

	return content.placed_transform(group, plant["index"]).basis == WildsChunkContent.NOTHING.basis
