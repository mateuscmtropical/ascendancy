extends GutTest
## Plantas e pedras do mundo gerado que quebram (features/wilds/wilds_breakables.gd,
## wilds_flora_breaker.gd): árvore quebra no toco e tomba, perto do estouro sai arrancada, fogo
## deixa o tronco preto, pedra estoura em cacos, corte parte a moita e leva a relva, soco não
## derruba árvore, e o estrago volta igual no pedaço recarregado (e com o chão de cratera em cima).

const WORLD_SEED: int = 4242
const STRONG: float = 3000.0

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _context: Node3D


func before_each() -> void:
	var spawn: Vector3

	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(spawn)
	_context = add_child_autoqfree(Node3D.new())


func test_a_strong_hit_snaps_a_tree_leaving_a_stump_and_a_falling_top() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var spot: Vector3 = _spot(plant) + Vector3.UP * WildsBreakables.STRIKE_HEIGHT
	var view: WildsChunkView = plant["view"]

	_strike(Impact.new(spot + Vector3.LEFT * 2.0, Vector3.RIGHT, 4.0, 900.0))

	assert_eq(_damage_of(plant), WildsBreakables.Damage.STUMP)
	assert_true(_is_hidden(plant), "a árvore sai do MultiMesh")
	assert_gt(_remnants(view).size(), 0, "fica o toco")
	assert_true(_has_obstacle(plant), "o toco ainda barra")
	assert_gt(_loose_pieces().size(), 0, "a copa cai solta")
	assert_true(_loose_pieces()[0].is_loose)


func test_a_hit_with_every_kind_ready_and_nothing_in_reach_goes_idle() -> void:
	var far_away: Vector3 = Vector3(100000.0, 0.0, 100000.0)

	for frame in WildsFlora.Kind.size() + 1:
		_breakables._process(0.0)

	_breakables.burn_at(far_away)
	_breakables._process(0.0)

	assert_false(_breakables.is_processing(), "sem fila e sem espécie a preparar, para de rodar")


## Cada célula de fogo percorria todas as plantas do pedaço: a explosão derrubava o fps por 10 s.
func test_a_burning_cell_only_looks_at_the_plants_beside_it() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var view: WildsChunkView = plant["view"]
	var spot: Vector3 = _spot(plant)
	var area: Rect2 = Rect2(spot.x, spot.z, 0.0, 0.0).grow(WildsBreakables.SPREAD_BURN_REACH)
	var index: WildsFloraIndex = WildsFloraIndex.new(view.chunk)
	var beside: Array[Vector2i] = index.plants_near(area)
	var everywhere: Array[Vector2i] = index.plants_near(view.chunk.area())

	assert_has(beside, Vector2i(plant["key"], plant["index"]), "acha a planta")
	assert_eq(everywhere.size(), _plant_count(view.chunk), "nenhuma fica de fora do índice")
	assert_lt(beside.size() * 20, everywhere.size(), "sem percorrer o pedaço inteiro")


func test_right_under_a_full_blast_the_tree_is_uprooted() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)

	assert_true(_has_obstacle(plant), "a árvore em pé barra")

	_strike(Impact.new(_spot(plant) + Vector3.UP * 0.6, Vector3.DOWN, 15.0, STRONG))

	assert_eq(_damage_of(plant), WildsBreakables.Damage.GONE)
	assert_false(_has_obstacle(plant), "nada em pé, nada barra")


func test_a_punch_does_not_fell_a_tree() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)

	_strike(Impact.new(_spot(plant) + Vector3(0.5, 1.0, 0.0), Vector3.LEFT, 1.0, 95.0))

	assert_eq(_damage_of(plant), -1)
	assert_false(_is_hidden(plant))


func test_a_rock_shatters_into_shards() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.STONE)

	_strike(Impact.new(_spot(plant) + Vector3.UP, Vector3.DOWN, 3.0, STRONG))

	assert_eq(_damage_of(plant), WildsBreakables.Damage.GONE)
	assert_gt(_loose_pieces().size(), 1, "vários cacos")


func test_a_cut_slices_a_bush() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.SHRUB)
	var spot: Vector3 = _spot(plant)

	_strike(Impact.new(spot + Vector3(-3.0, 0.5, 0.0), Vector3.RIGHT, 0.7, 2000.0, 6.0))

	assert_eq(_damage_of(plant), WildsBreakables.Damage.FLAT, "o pé da moita fica, baixo")
	assert_false(_is_hidden(plant))
	assert_gt(_loose_pieces().size(), 0, "o topo voa")


func test_a_cut_takes_the_grass_in_its_path() -> void:
	var grass: Dictionary = _plant_of(WildsFloraBreaker.Sort.LOW)
	var spot: Vector3 = _spot(grass)

	_strike(Impact.new(spot + Vector3(-3.0, 0.4, 0.0), Vector3.RIGHT, 0.7, 2000.0, 6.0))

	assert_eq(_damage_of(grass), WildsBreakables.Damage.GONE, "a relva no caminho some")
	assert_true(_is_hidden(grass))


func test_explosion_fire_chars_the_trees_it_does_not_snap() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var fireball: float = ExplosionEffect.blast_radius_of(STRONG) * ExplosionSpell.FIRE_SHARE
	var spell: ExplosionSpell = add_child_autoqfree(ExplosionSpell.new())
	var center: Vector3 = _spot(plant) + Vector3.LEFT * (fireball - 1.0)

	_breakables.take_world_impact(Impact.new(center, Vector3.DOWN, 15.0, STRONG), spell)
	_breakables.flush_jobs()

	assert_eq(_damage_of(plant), WildsBreakables.Damage.CHARRED)
	assert_gt(_remnants(plant["view"]).size(), 0, "fica o tronco pelado")


func test_a_reloaded_chunk_keeps_its_stumps_and_holes() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var view: WildsChunkView = plant["view"]
	var coords: Vector2i = view.chunk.coords
	var fresh: WildsChunkView
	var reloaded: Dictionary

	_strike(Impact.new(_spot(plant) + Vector3.LEFT * 2.0, Vector3.RIGHT, 4.0, 900.0))
	fresh = WildsChunkView.build(WildsChunkBuilder.build(_streamer.terrain, coords))
	_streamer.chunk_unloaded.emit(coords)
	_streamer.add_child(fresh)
	_streamer.chunk_loaded.emit(fresh.chunk, fresh)
	reloaded = {"view": fresh, "key": plant["key"], "index": plant["index"]}

	assert_true(_is_hidden(reloaded), "a árvore quebrada continua fora")
	assert_gt(_remnants(fresh).size(), 0, "o toco volta")


func test_a_scar_over_a_broken_tree_does_not_bring_it_back() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var scars: WildsScars = WildsScars.new()
	var spot: Vector3 = _spot(plant)
	var scar: WildsScar

	scars.streamer = _streamer
	add_child_autoqfree(scars)

	for view in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		scars._on_chunk_loaded(view.chunk, view)

	_strike(Impact.new(spot + Vector3.LEFT * 2.0, Vector3.RIGHT, 4.0, 900.0))
	scars.dig_crater(spot, 3.0, 1.0)
	scars.flush_jobs()
	scar = scars._scar_at(spot)
	scar.restore_flora()

	assert_true(_is_hidden(plant), "o chão de cratera sai e a árvore continua quebrada")


## Pelo caminho de verdade: Destruction.strike passa o impacto para as plantas.
func _strike(impact: Impact) -> void:
	Destruction.strike(impact, _context)
	_breakables.flush_jobs()


## Primeira planta do tipo nos pedaços carregados: view, key (chave de chunk.flora) e index.
func _plant_of(sort: WildsFloraBreaker.Sort) -> Dictionary:
	for view: WildsChunkView in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		var found: Dictionary = _first_in(view, sort, func(_spot: Vector3) -> bool: return true)

		if not found.is_empty():
			return found

	return {}


func _first_in(view: WildsChunkView, sort: WildsFloraBreaker.Sort, accepts: Callable) -> Dictionary:
	var chunk: WildsChunk = view.chunk

	for key: int in chunk.flora:
		var count: int = chunk.flora[key].size() / WildsChunk.TRANSFORM_FLOATS

		if WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) != sort:
			continue

		for index in count:
			var plant: Dictionary = {
				"view": view,
				"key": key,
				"index": index,
				"local": view.content().base_transform(key, index).origin,
			}

			if accepts.call(_spot(plant)):
				return plant

	return {}


func _has_obstacle(plant: Dictionary) -> bool:
	var view: WildsChunkView = plant["view"]
	var local: Vector3 = plant["local"]

	for obstacle in view.chunk.obstacles:
		if Vector2(obstacle.x, obstacle.z).distance_to(Vector2(local.x, local.z)) < 0.05:
			return true

	return false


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

	return content.placed_transform(group, plant["index"]).basis == WildsBreakables.HIDDEN.basis


func _remnants(view: WildsChunkView) -> Array[Node]:
	return view.content().get_children().filter(
		func(child: Node) -> bool: return child is MeshInstance3D
	)


func _loose_pieces() -> Array[Node]:
	return _breakables.get_children().filter(
		func(child: Node) -> bool: return child is BreakablePiece
	)


func _plant_count(chunk: WildsChunk) -> int:
	var floats: int = 0

	for key: int in chunk.flora:
		floats += chunk.flora[key].size()

	return floats / WildsChunk.TRANSFORM_FLOATS
