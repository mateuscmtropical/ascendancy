extends GutTest
## Tocos e troncos queimados no chão da explosão (features/wilds/wilds_remnants.gd): os do meio
## somem com ele, os da cratera descem com o chão, e nada volta a flutuar no pedaço recarregado.

const WORLD_SEED: int = 4242
const CRATER_RADIUS: float = 6.0
const CRATER_DEPTH: float = 4.0

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _scars: WildsScars
var _view: WildsChunkView
var _plant: Vector2i
var _foot: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_streamer.load_around(Wilds.find_spawn(_streamer.terrain))
	_find_tree()


## Os raios da carga deixavam tocos e troncos pretos, e eles ficavam no ar em cima da cratera.
func test_the_heart_of_the_blast_takes_the_stumps_earlier_hits_left() -> void:
	_break_tree()
	assert_gt(_standing().size(), 0, "o toco do raio")

	_blast()

	assert_eq(_standing().size(), 0)
	assert_eq(_breakables.damage_of(_view.chunk.coords)[_plant], WildsBreakables.Damage.GONE)
	_reload()
	assert_eq(_standing().size(), 0, "nem no pedaço que volta")


func test_the_fire_on_a_trunk_dies_when_the_blast_takes_it() -> void:
	var fire: WildsTreeFire = WildsTreeFire.light(_breakables, _foot, 5.0, 20.0)

	_blast()

	assert_true(fire.is_queued_for_deletion())


func test_a_stump_goes_down_with_the_ground_and_comes_back_with_it() -> void:
	var before: float
	var sunk: float

	_break_tree()
	before = _standing()[0].position.y
	sunk = _dig()

	assert_lt(sunk, -1.0)
	assert_almost_eq(_standing()[0].position.y, before + sunk, 0.05)

	_scars._scar_at(_foot).restore_flora()
	assert_almost_eq(_standing()[0].position.y, before, 0.001)


func test_a_tree_broken_inside_a_crater_leaves_its_stump_on_the_ground() -> void:
	var sunk: float = _dig()
	var stump: Node3D

	_break_tree()
	stump = _standing()[0]

	assert_almost_eq(stump.position.y, _foot.y + sunk + WildsFloraBreaker.STUMP_HEIGHT * 0.5, 0.4)


func test_a_reloaded_chunk_puts_the_stump_on_the_crater_floor() -> void:
	var before: float

	_break_tree()
	_dig()
	before = _standing()[0].position.y
	_reload()

	assert_almost_eq(_standing()[0].position.y, before, 0.05)


## Cada planta que quebrava percorria os restos de todas as outras do pedaço.
func test_a_plant_finds_its_own_remnants_without_looking_at_the_others() -> void:
	var remnants: WildsRemnants = add_child_autofree(WildsRemnants.new())
	var cut: Vector2i = Vector2i(3, 5)
	var other: Vector2i = Vector2i(3, 6)
	var nodes: Array[Node]

	remnants.add(cut, null, Transform3D.IDENTITY, null)
	remnants.add(other, null, Transform3D.IDENTITY, null)
	remnants.add_post(cut, Vector3.ZERO, 0.3, 2.0)
	nodes = remnants.get_children()
	remnants.shift_plant(cut, -2.0)

	assert_eq(remnants._nodes_by_plant[cut], [nodes[0], nodes[2]])
	assert_eq(nodes.map(func(node: Node3D) -> float: return node.position.y), [-2.0, 0.0, -1.0])

	remnants.take_out(WildsFloraHit.of_spell(_blast_impact(), autofree(ExplosionSpell.new())))
	assert_true(
		remnants._nodes_by_plant.values().all(func(left: Array) -> bool: return left.is_empty())
	)
	remnants.shift_plant(cut, 1.0)
	assert_eq(nodes[0].position.y, -2.0, "o que sumiu não é mais mexido")


func _blast_impact() -> Impact:
	var energy: float = ExplosionSpell.MAX_ENERGY

	return Impact.new(Vector3.ZERO, Vector3.DOWN, ExplosionSpell.radius_for(energy), energy)


func _find_tree() -> void:
	for view: WildsChunkView in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		for key: int in view.chunk.flora:
			var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(WildsFlora.kind_of(key))

			if sort == WildsFloraBreaker.Sort.TREE and not view.chunk.flora[key].is_empty():
				_view = view
				_plant = Vector2i(key, 0)
				_foot = view.chunk.origin() + view.content().base_transform(key, 0).origin

				return


func _break_tree() -> void:
	var bolt: Impact = Impact.new(_foot + Vector3.LEFT * 2.0, Vector3.RIGHT, 4.0, 900.0)

	_breakables.take_world_impact(bolt, _scars)
	_breakables.flush_jobs()


func _blast() -> void:
	var spell: ExplosionSpell = autofree(ExplosionSpell.new())
	var energy: float = ExplosionSpell.MAX_ENERGY
	var radius: float = ExplosionSpell.radius_for(energy)

	_breakables.take_world_impact(Impact.new(_foot, Vector3.DOWN, radius, energy), spell)
	_breakables.flush_jobs()


## Cava embaixo da árvore. Devolve quanto o chão dela subiu (negativo).
func _dig() -> float:
	_scars.dig_crater(_foot, CRATER_RADIUS, CRATER_DEPTH)
	_scars.flush_jobs()

	return _scars.height_at(_foot) - _streamer.height_at(_foot.x, _foot.z)


func _reload() -> void:
	var coords: Vector2i = _view.chunk.coords
	var fresh: WildsChunkView = WildsChunkView.build(
		WildsChunkBuilder.build(_streamer.terrain, coords)
	)

	_streamer.chunk_unloaded.emit(coords)
	_streamer.add_child(fresh)
	_streamer.chunk_loaded.emit(fresh.chunk, fresh)
	_scars.flush_jobs()
	_view = fresh


## O que está parado no pé da árvore testada.
func _standing() -> Array:
	var foot: Vector2 = Vector2(_foot.x, _foot.z)

	return _view.content().remnants.get_children().filter(
		func(node: Node3D) -> bool:
			var spot: Vector3 = node.global_position

			return (
				not node.is_queued_for_deletion()
				and foot.distance_to(Vector2(spot.x, spot.z)) < 0.6
			)
	)
