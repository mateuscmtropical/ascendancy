extends GutTest
## Peças em branco da carga (WildsFloraDebris.prepare_blanks): enquanto a explosão carrega, os
## corpos das peças que vão voar já entram na cena sem malha nem forma, e no estouro soltar uma
## árvore ou um caco de pedra é só vestir um deles. A peça vestida sai igual à feita na hora.

const WORLD_SEED: int = 4242
const STRONG: float = 3000.0
const HIT_ENERGY: float = 900.0

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _context: Node3D
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_context = add_child_autoqfree(Node3D.new())


## Os brancos entram aos poucos (no máximo BLANKS_PER_FRAME por quadro), não todos no da carga.
func test_the_charge_brings_the_blanks_in_a_few_per_frame() -> void:
	var debris: WildsFloraDebris = _breakables.get_node("Debris")

	debris.prepare_blanks(WildsFloraDebris.MAX_BLANKS)
	assert_eq(debris.blank_count(), 0, "nada entra no quadro do pedido")

	debris._process(0.0)
	assert_eq(debris.blank_count(), WildsFloraDebris.BLANKS_PER_FRAME, "um quadro traz poucos")

	await wait_process_frames(WildsFloraDebris.MAX_BLANKS / WildsFloraDebris.BLANKS_PER_FRAME + 2)
	assert_eq(debris.blank_count(), WildsFloraDebris.MAX_BLANKS)


## Explosão prevista: o que voa no estouro são os corpos que já esperavam na cena.
func test_a_foreseen_blast_throws_the_blanks_it_brought() -> void:
	var debris: WildsFloraDebris = _breakables.get_node("Debris")
	var stone: Vector3 = _foot_of(WildsFloraBreaker.Sort.STONE)
	var impact: Impact = Impact.new(stone + Vector3.UP, Vector3.DOWN, 3.0, HIT_ENERGY)
	var waiting: Array[Node] = []
	var thrown: Array[Node] = []

	_breakables.foresee_world_impact(impact, _context)
	await wait_process_frames(WildsFloraDebris.MAX_BLANKS / WildsFloraDebris.BLANKS_PER_FRAME + 2)
	waiting = debris.get_children()

	_breakables.take_world_impact(impact, _context)
	_breakables.flush_jobs()
	thrown = debris.get_children().filter(func(node: Node) -> bool: return node.is_loose)

	assert_gt(thrown.size(), 0, "a pedra estourou")
	assert_true(thrown.all(func(node: Node) -> bool: return waiting.has(node)), "todos de branco")
	assert_eq(debris.blank_count(), WildsFloraDebris.MAX_BLANKS - thrown.size())


## A mesma árvore jogada pelo mesmo golpe: vestida de um branco ou feita na hora, sai igual.
func test_a_dressed_blank_flies_like_a_piece_made_on_the_spot() -> void:
	var kind: WildsFlora.Kind = WildsFlora.Kind.APPLE_TREE
	var placed: Transform3D = Transform3D(
		Basis.from_euler(Vector3(0.0, 0.7, 0.0)).scaled(Vector3.ONE * 1.3), Vector3(4.0, 2.0, -3.0)
	)
	var hit: WildsFloraHit = WildsFloraHit.new(
		Impact.new(placed.origin + Vector3(-2.0, 1.0, 0.5), Vector3.RIGHT, 4.0, HIT_ENERGY), 0.0
	)
	var plain: WildsFloraDebris = add_child_autofree(WildsFloraDebris.new())
	var ready: WildsFloraDebris = add_child_autofree(WildsFloraDebris.new())
	var made: BreakablePiece
	var dressed: BreakablePiece

	WildsFloraBreaker.prepare(kind)
	ready.prepare_blanks(1)
	await wait_process_frames(2)
	assert_eq(ready.blank_count(), 1)

	made = plain.throw(WildsFloraBreaker.whole(kind), placed, kind, hit)
	dressed = ready.throw(WildsFloraBreaker.whole(kind), placed, kind, hit)

	assert_eq(ready.blank_count(), 0, "a peça veio do branco")
	assert_eq(dressed.global_transform, made.global_transform)
	assert_eq(dressed.linear_velocity, made.linear_velocity)
	assert_eq(dressed.angular_velocity, made.angular_velocity)
	assert_eq(dressed.mass, made.mass)
	assert_eq(dressed.local_bounds(), made.local_bounds())
	assert_eq(dressed.substance, made.substance)
	assert_eq(dressed.collision_layer, made.collision_layer)
	assert_eq(dressed.collision_mask, made.collision_mask)
	assert_eq(dressed.is_loose, made.is_loose)
	assert_eq(dressed.freeze, made.freeze)
	assert_eq(_view(dressed).mesh, _view(made).mesh)
	assert_eq(_view(dressed).scale, _view(made).scale)
	assert_eq(_view(dressed).transform, _view(made).transform)
	assert_eq(_shape(dressed).points, _shape(made).points)
	assert_eq(dressed.get_child_count(), made.get_child_count())


## Cada caco montava o próprio casco, e um que ninguém usava: os oito têm o mesmo tamanho.
func test_the_shards_of_a_stone_share_one_hull_the_size_of_each() -> void:
	var kind: WildsFlora.Kind = WildsFlora.Kind.ROCK
	var placed: Transform3D = Transform3D(
		Basis.from_euler(Vector3(0.0, 0.7, 0.0)).scaled(Vector3(1.3, 1.1, 1.3)),
		Vector3(4.0, 2.0, -3.0)
	)
	var hit: WildsFloraHit = WildsFloraHit.new(
		Impact.new(placed.origin + Vector3(-2.0, 1.0, 0.5), Vector3.DOWN, 4.0, HIT_ENERGY), 0.0
	)
	var debris: WildsFloraDebris = add_child_autofree(WildsFloraDebris.new())
	var hulls: Dictionary[Shape3D, bool] = {}

	debris.throw_plant(WildsThrownPlant.new(kind, placed, hit), hit)

	for piece: BreakablePiece in debris.get_children():
		var bounds: AABB = piece.local_bounds()

		hulls[_shape(piece)] = true
		assert_eq(_shape(piece).points, WildsFloraBreaker._box_points(bounds))

	assert_eq(debris.get_child_count(), 8)
	assert_eq(hulls.size(), 1)


## A árvore no fogo da magia levava a meia fuligem de toda peça jogada e logo a cheia: os
## materiais dela eram trocados duas vezes no quadro do estouro. Sai preta de uma vez.
func test_a_burning_tree_is_blackened_once() -> void:
	var kind: WildsFlora.Kind = WildsFlora.Kind.APPLE_TREE
	var placed: Transform3D = Transform3D(Basis.IDENTITY, Vector3(4.0, 2.0, -3.0))
	var fire: WildsFloraHit = WildsFloraHit.new(
		Impact.new(placed.origin + Vector3(-2.0, 1.0, 0.5), Vector3.DOWN, 4.0, STRONG), 30.0
	)
	var debris: WildsFloraDebris = add_child_autofree(WildsFloraDebris.new())
	var blackened: Array[float] = []
	var trunk: BreakablePiece

	WildsFloraBreaker.prepare(kind)
	debris.prepare_blanks(1)
	await wait_process_frames(2)
	trunk = debris._blanks[0]
	trunk.scorched.connect(func(piece: BreakablePiece) -> void: blackened.append(piece._scorch))

	debris.throw_plant(WildsThrownPlant.new(kind, placed, fire), fire)

	assert_true(trunk.is_loose, "o tronco voou")
	assert_eq(blackened, [1.0], "uma fuligem só, a cheia")


## Os cacos da pedra no fogo seguem com a meia fuligem de sempre, e fora do fogo com nenhuma.
func test_the_shards_of_a_stone_keep_the_soot_of_a_thrown_piece() -> void:
	var kind: WildsFlora.Kind = WildsFlora.Kind.ROCK
	var placed: Transform3D = Transform3D(Basis.IDENTITY, Vector3(4.0, 2.0, -3.0))
	var blow: Impact = Impact.new(
		placed.origin + Vector3(-2.0, 1.0, 0.5), Vector3.DOWN, 4.0, STRONG
	)
	var burnt: WildsFloraDebris = add_child_autofree(WildsFloraDebris.new())
	var clean: WildsFloraDebris = add_child_autofree(WildsFloraDebris.new())
	var fire: WildsFloraHit = WildsFloraHit.new(blow, 30.0)
	var plain: WildsFloraHit = WildsFloraHit.new(blow, 0.0)

	burnt.throw_plant(WildsThrownPlant.new(kind, placed, fire), fire)
	clean.throw_plant(WildsThrownPlant.new(kind, placed, plain), plain)

	assert_eq(burnt.get_child_count(), 8)
	assert_eq(
		burnt.get_children().map(func(piece: BreakablePiece) -> float: return piece._scorch),
		[0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]
	)
	assert_eq(
		clean.get_children().map(func(piece: BreakablePiece) -> float: return piece._scorch),
		[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	)


## A thread do golpe já deixa o casco e o voo prontos: têm de ser os mesmos contados no quadro.
func test_what_the_sweep_counted_flies_like_what_is_counted_on_the_spot() -> void:
	var spell: ExplosionSpell = autofree(ExplosionSpell.new())
	var blast: Impact = Impact.new(
		_foot_of(WildsFloraBreaker.Sort.TREE),
		Vector3.DOWN,
		ExplosionSpell.radius_for(STRONG),
		STRONG
	)
	var strike: Impact = Impact.new(
		_foot_of(WildsFloraBreaker.Sort.STONE) + Vector3.UP, Vector3.DOWN, 12.0, STRONG
	)
	var counted: Array = await _flights(WildsFloraHit.of_spell(blast, spell), true)
	var plain: Array = await _flights(WildsFloraHit.of_spell(blast, spell), false)

	assert_gt(counted.size(), 10)
	assert_eq(counted, plain, "explosão")

	counted = await _flights(WildsFloraHit.new(strike, 0.0), true)
	plain = await _flights(WildsFloraHit.new(strike, 0.0), false)

	assert_gt(counted.size(), 8)
	assert_eq(counted, plain, "golpe sem fogo")


## Outro golpe pode derrubar a árvore entre a conta e a vez dela.
func test_a_tree_that_moved_after_the_count_flies_from_where_it_is() -> void:
	var plant: Array = _plant_of(WildsFloraBreaker.Sort.TREE)
	var content: WildsChunkContent = plant[0]
	var key: int = plant[1]
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var moved: Transform3D = content.base_transform(key, 0)
	var foot: Vector3 = content.chunk().origin() + moved.origin
	var hit: WildsFloraHit = WildsFloraHit.new(
		Impact.new(foot + Vector3(-2.0, 1.0, 0.0), Vector3.DOWN, 8.0, STRONG), 0.0
	)
	var pieces: Array[Node]
	var flying: Array[Node]

	_count(hit)
	moved = Transform3D(
		Basis(Vector3.RIGHT, 1.2) * moved.basis, moved.origin + Vector3(1.0, 0.5, 0.0)
	)
	content.set_base(key, 0, moved)
	_breakables.flush_jobs()
	moved.origin += content.chunk().origin()
	pieces = _breakables.get_node("Debris").get_children()
	flying = pieces.filter(
		func(piece: Node3D) -> bool: return piece.global_position.is_equal_approx(moved.origin)
	)

	assert_eq(flying.size(), 1)
	assert_eq(
		flying[0].linear_velocity,
		WildsFloraDebris.velocity_of(WildsFloraBreaker.whole(kind), moved, kind, hit)
	)
	assert_false(
		pieces.any(func(piece: Node3D) -> bool: return piece.global_position.is_equal_approx(foot))
	)


## A explosão encosta em mais pedras do que quebra, e cada uma ia para a fila.
func test_a_stone_that_holds_out_never_enters_the_queue() -> void:
	var plant: Array = _plant_of(WildsFloraBreaker.Sort.STONE)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(plant[1])
	var placed: Transform3D = _breakables._world_transform(plant[0], plant[1], 0)
	var weak: WildsFloraHit = WildsFloraHit.new(
		Impact.new(placed.origin + Vector3.RIGHT * 25.0, Vector3.DOWN, 30.0, HIT_ENERGY), 0.0
	)
	var queued: Array

	_count(weak)
	queued = weak.jobs_outward().map(
		func(job: Callable) -> Array: return job.get_bound_arguments().slice(0, 3)
	)

	assert_true(weak.touches(placed, kind), "o golpe chega nela")
	assert_false(weak.beats(placed, kind), "e ela aguenta")
	assert_gt(queued.size(), 0)
	assert_does_not_have(queued, plant + [0])


## As peças que hit joga, na ordem, e o estrago; sem keeps_count, o que a thread contou sai antes.
func _flights(hit: WildsFloraHit, keeps_count: bool) -> Array:
	var flights: Array

	_count(hit)
	assert_gt(hit.thrown_from.size(), 0)

	if not keeps_count:
		hit.thrown_from.clear()

	_breakables.flush_jobs()
	flights = _breakables.get_node("Debris").get_children().map(_flight_of)
	flights.append(_breakables.harm.by_chunk.duplicate(true))
	Destruction.restore_world(get_tree())
	await wait_process_frames(2)

	return flights


func _flight_of(piece: BreakablePiece) -> Array:
	return [
		piece.global_transform,
		piece.linear_velocity,
		piece.angular_velocity,
		piece.mass,
		piece.local_bounds(),
		_view(piece).mesh,
		_view(piece).scale,
		_shape(piece).points,
	]


## A thread conta hit e as tarefas dele ficam na fila.
func _count(hit: WildsFloraHit) -> void:
	_breakables._queue(_breakables._sweep(hit, _breakables._contents_near(hit)))

	while _breakables._jobs.is_held():
		OS.delay_msec(1)


func _view(piece: BreakablePiece) -> MeshInstance3D:
	return piece.find_children("*", "MeshInstance3D", false, false)[0]


func _shape(piece: BreakablePiece) -> ConvexPolygonShape3D:
	return piece.find_children("*", "CollisionShape3D", false, false)[0].shape


## Pé (mundo) da planta de _plant_of.
func _foot_of(sort: WildsFloraBreaker.Sort) -> Vector3:
	var plant: Array = _plant_of(sort)
	var content: WildsChunkContent = plant[0]

	return content.chunk().origin() + content.base_transform(plant[1], 0).origin


## Pedaço e chave de uma planta (a de índice 0) do tipo sort ainda em pé num pedaço carregado.
func _plant_of(sort: WildsFloraBreaker.Sort) -> Array:
	for view in _streamer.views_in(Rect2(_spawn.x, _spawn.z, 0.0, 0.0).grow(WildsChunk.SIZE)):
		var key: int = _first_key(view.content(), sort)

		if key >= 0:
			return [view.content(), key]

	return []


func _first_key(content: WildsChunkContent, sort: WildsFloraBreaker.Sort) -> int:
	for key: int in content.chunk().flora:
		var placed: Transform3D = content.base_transform(key, 0)
		var is_sort: bool = WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) == sort

		if is_sort and placed.basis != WildsChunkContent.NOTHING.basis:
			return key

	return -1
