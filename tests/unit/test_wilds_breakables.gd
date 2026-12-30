extends GutTest
## Plantas e pedras do mundo gerado que quebram (features/wilds/wilds_breakables.gd,
## wilds_flora_breaker.gd): árvore quebra no toco e tomba, perto do estouro sai arrancada, fogo
## deixa o tronco preto, pedra estoura em cacos, corte parte a moita e leva a relva, soco não
## derruba árvore, e o estrago volta igual no pedaço recarregado (e com o chão de cratera em cima).

const WORLD_SEED: int = 4242
const STRONG: float = 3000.0
## Até onde do pé uma peça ou toco ainda é da planta testada (m).
const FOOT_RADIUS: float = 0.6

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _context: Node3D
var _spot_before: Vector3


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


## Na explosão cheia 38 mil plantinhas na frente da fila deixavam as árvores caindo 8 s depois.
func test_what_stands_breaks_before_the_grass() -> void:
	var hit: WildsFloraHit = WildsFloraHit.new(
		Impact.new(Vector3.ZERO, Vector3.DOWN, 4.0, 900.0), 0.0
	)
	var order: Array[String] = []

	hit.add_low_job(0, order.append.bind("relva"))
	hit.add_job(9, order.append.bind("longe"))
	hit.add_job(1, order.append.bind("perto"))

	for job in hit.jobs_outward():
		job.call()

	assert_eq(order, ["perto", "longe", "relva"] as Array[String])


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
	var index: WildsFloraIndex = WildsFloraIndex.new(view.chunk.flora, view.chunk.origin())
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


## Anéis pedidos pelo dono do jogo: evapora, voa em chamas, tomba, só balança.
func test_each_ring_of_an_explosion_does_its_own_damage_to_a_tree() -> void:
	var blast: float = ExplosionEffect.blast_radius_of(STRONG)
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)

	_explode(plant, blast * BlastZones.FELL_SHARE + 1.0)
	assert_eq(_damage_of(plant), -1, "fora dos anéis só balança")

	_explode(plant, blast * BlastZones.BURN_SHARE + 0.1)
	assert_eq(_damage_of(plant), WildsBreakables.Damage.FELLED, "logo depois do fogo tomba")
	assert_false(_has_obstacle(plant))
	assert_eq(_at_foot(_loose_pieces()).size(), 0, "tombar não gasta corpo físico")

	_explode(plant, blast * BlastZones.BURN_SHARE - 2.0)
	assert_eq(_damage_of(plant), WildsBreakables.Damage.GONE)
	assert_gt(_at_foot(_loose_pieces()).size(), 0, "no anel do fogo ela voa em chamas")


func test_the_heart_of_an_explosion_leaves_nothing_flying() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var stone: Dictionary = _plant_of(WildsFloraBreaker.Sort.STONE)

	_explode(stone, 1.0)
	assert_eq(_damage_of(stone), WildsBreakables.Damage.GONE)
	assert_eq(_at_foot(_loose_pieces()).size(), 0, "nem caco")

	_explode(plant, 1.0)
	assert_eq(_damage_of(plant), WildsBreakables.Damage.GONE)
	assert_eq(_at_foot(_loose_pieces()).size(), 0, "nem tronco voando")
	assert_eq(_at_foot(_remnants(plant["view"])).size(), 0, "nem toco")


func test_a_felled_tree_lies_on_the_ground_and_stays_after_a_reload() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var view: WildsChunkView = plant["view"]
	var lying: Transform3D
	var fresh: WildsChunkView

	_explode(plant, ExplosionEffect.blast_radius_of(STRONG) * BlastZones.BURN_SHARE + 0.1)
	lying = view.content().base_transform(plant["key"], plant["index"])

	assert_gt(lying.basis.y.normalized().angle_to(Vector3.UP), deg_to_rad(45.0), "deitada")

	_streamer.load_around(Vector3(1.0e4, 0.0, 1.0e4))
	_streamer.load_around(_spot_before)
	fresh = _streamer.views_in(Rect2(_spot_before.x, _spot_before.z, 0.1, 0.1))[0]

	assert_almost_eq(
		fresh.content().base_transform(plant["key"], plant["index"]).basis.y,
		lying.basis.y,
		Vector3.ONE * 0.01
	)


## Estoura a magia a distance metros do pé da planta.
## O motor joga fora os desenhos prontos quando uma opção gráfica muda, e a primeira árvore que caía
## depois disso travava o jogo quase um segundo.
func test_a_graphics_option_prepares_every_kind_again() -> void:
	_streamer.breakables._unprepared_kinds = []
	GameSettings.setting_changed.emit(GameSettings.Setting.MASTER_VOLUME)
	assert_eq(_streamer.breakables._unprepared_kinds.size(), 0)

	GameSettings.setting_changed.emit(GameSettings.Setting.SHADOWS)
	assert_eq(_streamer.breakables._unprepared_kinds.size(), WildsFlora.Kind.size())


func _explode(plant: Dictionary, distance: float) -> void:
	var spell: ExplosionSpell = add_child_autoqfree(ExplosionSpell.new())
	var radius: float = ExplosionSpell.radius_for(STRONG)

	_spot_before = _spot(plant)
	_breakables.take_world_impact(
		Impact.new(_spot_before + Vector3.LEFT * distance, Vector3.DOWN, radius, STRONG), spell
	)
	_breakables.flush_jobs()


## O pedaço inteiro quebrava numa tarefa só: 50 ms de quadro parado no instante do estouro.
func test_a_blast_breaks_at_most_one_standing_plant_per_job() -> void:
	var spot: Vector3 = _spot(_plant_of(WildsFloraBreaker.Sort.TREE))
	var broken: int = 0
	var most_at_once: int = 0

	_breakables.take_world_impact(Impact.new(spot, Vector3.DOWN, 40.0, STRONG * 4.0), _context)

	while not _breakables._jobs.is_empty():
		var before: int = broken

		_breakables._jobs.run(0)
		broken = _standing_broken()
		most_at_once = maxi(most_at_once, broken - before)

	assert_gt(broken, 5, "o estouro pegou várias plantas em pé")
	assert_eq(most_at_once, 1)


## Como a onda de um estouro de verdade: o que está em pé perto do centro quebra antes do que está
## longe (a relva vem depois, na mesma ordem).
func test_a_blast_breaks_from_its_center_outward() -> void:
	var center: Vector3 = _spot(_plant_of(WildsFloraBreaker.Sort.TREE))
	var blast: Impact = Impact.new(center, Vector3.DOWN, 40.0, STRONG * 4.0)
	var hit: WildsFloraHit = WildsFloraHit.new(blast, 0.0)
	var rings: Array[int] = []
	var steps_back: int = 0

	_breakables._queue(_breakables._sweep(hit, _breakables._contents_near(hit)))

	while _breakables._jobs._jobs[_breakables._jobs._next].get_method() != &"_hit_standing":
		_breakables._jobs.run(0)

	for job in _breakables._jobs._jobs.slice(_breakables._jobs._next).filter(_is_standing_job):
		rings.append(_ring_of_job(job, hit))

	for index in range(1, rings.size()):
		steps_back += int(rings[index] < rings[index - 1])

	assert_eq(rings[0], 0, "começa no centro")
	assert_gt(rings[-1], 8, "e vai até a borda")
	assert_eq(steps_back, 0, "nada de dentro quebra depois do que está fora")


func test_a_reloaded_chunk_keeps_its_stumps_and_holes() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE, WildsFlora.Kind.size())
	var view: WildsChunkView = plant["view"]
	var coords: Vector2i = view.chunk.coords
	var fresh: WildsChunkView
	var reloaded: Dictionary

	assert_gt(plant["key"], WildsFlora.Kind.size() - 1, "de uma espécie repartida em grupos")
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


## O botão "restaurar mundo" devolvia o chão, e as árvores da explosão continuavam quebradas.
func test_restore_world_brings_every_plant_back() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var view: WildsChunkView = plant["view"]
	var chunk: WildsChunk = view.chunk
	var flora: Dictionary = chunk.flora.duplicate(true)
	var obstacle_count: int = chunk.obstacles.size()

	_strike(Impact.new(_spot(plant) + Vector3.LEFT * 2.0, Vector3.RIGHT, 4.0, 900.0))
	_explode(_plant_of(WildsFloraBreaker.Sort.TREE), 12.0)
	assert_ne(chunk.flora, flora, "quebrou")
	assert_lt(chunk.obstacles.size(), obstacle_count)

	Destruction.restore_world(get_tree())
	await wait_process_frames(2)

	assert_eq(chunk.flora, flora, "toda planta como nasceu")
	assert_false(_is_hidden(plant), "e desenhada")
	assert_eq(chunk.obstacles.size(), obstacle_count)
	assert_eq(_shape_count(view.content()), obstacle_count)
	assert_eq(_remnants(view).size(), 0, "nenhum toco")
	assert_eq(_loose_pieces().size(), 0)
	assert_eq(_damage_of(plant), -1, "nem guardado para quando o pedaço voltar")
	assert_eq(get_tree().get_nodes_in_group(Destruction.RESTORABLE_GROUP).filter(_is_tree_fire), [])


## Com a explosão ainda quebrando o mundo (a fila leva segundos), nada mais quebra depois do botão.
func test_restore_world_in_the_middle_of_a_blast_stops_it() -> void:
	var plant: Dictionary = _plant_of(WildsFloraBreaker.Sort.TREE)
	var chunk: WildsChunk = plant["view"].chunk
	var flora: Dictionary = chunk.flora.duplicate(true)

	_breakables.take_world_impact(
		Impact.new(_spot(plant), Vector3.DOWN, 40.0, STRONG * 4.0), _context
	)

	while _standing_broken() < 3:
		_breakables._jobs.run(0)

	Destruction.restore_world(get_tree())
	_breakables.flush_jobs()

	assert_eq(chunk.flora, flora)
	assert_eq(_standing_broken(), 0)


## Pelo caminho de verdade: Destruction.strike passa o impacto para as plantas.
func _strike(impact: Impact) -> void:
	Destruction.strike(impact, _context)
	_breakables.flush_jobs()


## Primeira planta do tipo nos pedaços carregados: view, key (chave de chunk.flora) e index.
## least_key: a chave a partir da qual procurar (Kind.size(): só as espécies repartidas em grupos).
func _plant_of(sort: WildsFloraBreaker.Sort, least_key: int = 0) -> Dictionary:
	for view: WildsChunkView in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		var found: Dictionary = _first_in(
			view, sort, func(_spot: Vector3) -> bool: return true, least_key
		)

		if not found.is_empty():
			return found

	return {}


func _first_in(
	view: WildsChunkView, sort: WildsFloraBreaker.Sort, accepts: Callable, least_key: int = 0
) -> Dictionary:
	var chunk: WildsChunk = view.chunk

	for key: int in chunk.flora:
		var count: int = chunk.flora[key].size() / WildsChunk.TRANSFORM_FLOATS

		if key < least_key or WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) != sort:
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


## Anel da primeira planta de uma tarefa de _hit_plants.
func _ring_of_job(job: Callable, hit: WildsFloraHit) -> int:
	var arguments: Array = job.get_bound_arguments()
	var content: WildsChunkContent = arguments[0]
	var index: int = arguments[2]
	var foot: Vector3 = (
		content.chunk().origin() + content.base_transform(arguments[1], index).origin
	)

	return hit.ring_of(Vector2(foot.x, foot.z))


## Árvores, moitas e pedras com estrago em todos os pedaços.
func _standing_broken() -> int:
	var count: int = 0

	for damage: Dictionary in _breakables.harm.by_chunk.values():
		count += damage.keys().filter(_is_standing_kind).size()

	return count


func _is_standing_kind(plant: Vector2i) -> bool:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(plant.x)

	return WildsFloraBreaker.sort_of(kind) != WildsFloraBreaker.Sort.LOW


func _shape_count(content: WildsChunkContent) -> int:
	return (content.get_node("Obstacles") as StaticBody3D).get_shape_owners().size()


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

	return content.placed_transform(group, plant["index"]).basis == WildsChunkContent.NOTHING.basis


func _remnants(view: WildsChunkView) -> Array[Node]:
	return view.content().remnants.get_children().filter(
		func(child: Node) -> bool: return child is MeshInstance3D
	)


## Só o que é da planta do último estouro: as vizinhas quebram no anel delas.
func _at_foot(nodes: Array[Node]) -> Array[Node]:
	var foot: Vector2 = Vector2(_spot_before.x, _spot_before.z)

	return nodes.filter(
		func(node: Node3D) -> bool:
			var spot: Vector3 = node.global_position

			return foot.distance_to(Vector2(spot.x, spot.z)) < FOOT_RADIUS
	)


func _is_tree_fire(node: Node) -> bool:
	return node is WildsTreeFire and not node.is_queued_for_deletion()


func _loose_pieces() -> Array[Node]:
	return _breakables.get_node("Debris").get_children().filter(
		func(child: Node) -> bool: return child is BreakablePiece
	)


func _plant_count(chunk: WildsChunk) -> int:
	var floats: int = 0

	for key: int in chunk.flora:
		floats += chunk.flora[key].size()

	return floats / WildsChunk.TRANSFORM_FLOATS


func _is_standing_job(job: Callable) -> bool:
	return job.get_method() == &"_hit_standing"
