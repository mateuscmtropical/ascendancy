extends GutTest
## Cascos de colisão montados na carga (WildsHullForge): a explosão prevista já sabe quais árvores
## e pedras vai jogar, e o casco de cada uma fica pronto antes do estouro. No golpe as peças saem
## com esses cascos (não com outros feitos na hora), iguais aos que seriam feitos.

const WORLD_SEED: int = 4242
const STRONG: float = 3000.0

var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _hulls: WildsHullForge
var _spell: ExplosionSpell
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	_hulls = _breakables.get_node("Hulls")
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_spell = autofree(ExplosionSpell.new())


## O que o estouro previsto joga sai com o casco que a carga montou, sem fazer nenhum na hora.
func test_a_foreseen_blast_throws_with_the_hulls_the_charge_built() -> void:
	var blast: Impact = _blast()
	var built: Dictionary[Shape3D, bool] = {}
	var thrown: Array[Node]
	var plants: int

	_breakables.foresee_world_impact(blast, _spell)
	await _wait_for_the_forge()
	plants = _foreseen().hit.thrown_from.size()

	for hull: ConvexPolygonShape3D in _hulls._hull_by_points.values():
		built[hull] = true

	assert_gt(plants, 10, "a explosão joga árvores e pedras")
	assert_eq(_hulls.ready_count(), _distinct_hulls(_foreseen()), "um casco por planta jogada")

	_breakables.take_world_impact(blast, _spell)
	_breakables.flush_jobs()
	thrown = _loose_pieces().filter(_is_plant_or_shard)

	assert_eq(_hulls.taken_count, plants, "cada planta jogada levou um casco pronto")
	assert_eq(_hulls.missed_count, 0, "nenhum casco foi feito no estouro")
	assert_gt(thrown.size(), 10)
	assert_true(
		thrown.all(func(piece: Node) -> bool: return built.has(_shape(piece))),
		"as peças voam com os cascos da carga"
	)


## O casco pronto tem os mesmos cantos do que a planta faria na hora.
func test_a_built_hull_has_the_points_of_one_made_on_the_spot() -> void:
	_breakables.foresee_world_impact(_blast(), _spell)
	await _wait_for_the_forge()

	assert_gt(_hulls.ready_count(), 10)

	for thrown: WildsThrownPlant in _foreseen().hit.thrown_from.values():
		var made: ConvexPolygonShape3D = WildsFloraBreaker.hull_with(thrown.hull_points)

		assert_eq(_hulls._hull_by_points[thrown.hull_points].points, made.points)


## As mesmas peças, dos mesmos lugares, para os mesmos lados: com os cascos da carga ou feitos na
## hora, o estouro solta tudo igual.
func test_the_blast_flies_the_same_with_built_hulls_and_without() -> void:
	var blast: Impact = _blast()
	var built: Array
	var plain: Array
	var taken: int

	_breakables.foresee_world_impact(blast, _spell)
	await _wait_for_the_forge()
	_breakables.take_world_impact(blast, _spell)
	_breakables.flush_jobs()
	built = _flights()
	taken = _hulls.taken_count
	assert_gt(taken, 10)

	Destruction.restore_world(get_tree())
	await wait_process_frames(2)
	_breakables.take_world_impact(blast, _spell)
	_breakables.flush_jobs()
	plain = _flights()

	assert_eq(_hulls.taken_count, taken, "a segunda vez não tinha casco pronto")
	assert_gt(plain.size(), 10)
	assert_eq(built, plain)


## Os cascos entram aos poucos (no máximo HULLS_PER_FRAME por quadro), não todos num quadro só.
func test_the_charge_builds_a_few_hulls_per_frame() -> void:
	_breakables.foresee_world_impact(_blast(), _spell)
	OwnThreads.wait_for(_foreseen().task)
	assert_eq(_hulls.ready_count(), 0, "nada é montado no quadro do pedido")

	_hulls._process(0.0)
	assert_eq(_hulls.ready_count(), WildsHullForge.HULLS_PER_FRAME)

	_hulls._process(0.0)
	assert_eq(_hulls.ready_count(), WildsHullForge.HULLS_PER_FRAME * 2)


## Soltou antes de a carga acabar: os prontos são usados, o resto é feito na hora de cada planta e
## a montagem adiantada para (não concorre com o estouro).
func test_a_blast_released_early_makes_the_missing_hulls_on_the_spot() -> void:
	var blast: Impact = _blast()
	var plants: int

	_breakables.foresee_world_impact(blast, _spell)
	OwnThreads.wait_for(_foreseen().task)
	_hulls._process(0.0)
	plants = _foreseen().hit.thrown_from.size()

	_breakables.take_world_impact(blast, _spell)
	assert_true(_hulls.is_idle(), "o golpe para a montagem adiantada")

	_breakables.flush_jobs()

	assert_eq(_hulls.taken_count, WildsHullForge.HULLS_PER_FRAME)
	assert_eq(_hulls.missed_count, plants - WildsHullForge.HULLS_PER_FRAME)
	assert_eq(_hulls.ready_count(), 0)


## A mira mudou: o golpe que veio não é o previsto, e os cascos montados para o previsto não servem
## a ninguém. Antes ficavam presos, e a cada carga desistida mais cascos (e formas do Jolt) a mais.
func test_the_hulls_of_a_foreseen_blast_that_never_came_are_dropped() -> void:
	var elsewhere: Impact = _blast()

	_breakables.foresee_world_impact(_blast(), _spell)
	await _wait_for_the_forge()
	assert_gt(_hulls.ready_count(), 10)

	elsewhere.origin += Vector3(0.0, 0.0, 90.0)
	_breakables.take_world_impact(elsewhere, _spell)
	_breakables.flush_jobs()

	assert_eq(_hulls.ready_count(), 0)


## O que o golpe não levou (planta vaporizada no meio, por exemplo) sai quando o estrago acaba.
func test_the_hulls_the_blast_did_not_take_are_dropped_when_its_work_is_done() -> void:
	var blast: Impact = _blast()

	_breakables.foresee_world_impact(blast, _spell)
	await _wait_for_the_forge()
	_breakables.take_world_impact(blast, _spell)
	_breakables.flush_jobs()

	assert_eq(_hulls.ready_count(), 0)


## Golpe que ninguém previu: tudo como antes, cada planta faz o casco dela.
func test_an_unforeseen_blast_makes_every_hull_on_the_spot() -> void:
	_breakables.take_world_impact(_blast(), _spell)
	_breakables.flush_jobs()

	assert_eq(_hulls.taken_count, 0)
	assert_gt(_hulls.missed_count, 10)
	assert_gt(_loose_pieces().size(), 10)


## A conta largada (a mira mudou) não deixa casco na fila.
func test_a_cancelled_count_builds_nothing() -> void:
	_breakables.foresee_world_impact(_blast(), _spell)
	_breakables._foresight.clear()
	_hulls._process(0.0)

	assert_eq(_hulls.ready_count(), 0)
	assert_true(_hulls.is_idle())


## Os cascos de uma conta largada saem aos poucos: todos no quadro do estouro eram um soluço.
func test_a_dropped_count_lets_its_hulls_go_a_few_per_frame() -> void:
	var ready: int

	_breakables.foresee_world_impact(_blast(), _spell)
	await _wait_for_the_forge()
	ready = _hulls.ready_count()
	_breakables._foresight.clear()
	_hulls.stop()
	assert_eq(_hulls.ready_count(), ready, "nada sai no golpe")

	_hulls._process(0.0)
	assert_eq(_hulls.ready_count(), maxi(ready - WildsHullForge.DROPS_PER_FRAME, 0))

	while not _hulls.is_idle():
		_hulls._process(0.0)

	assert_eq(_hulls.ready_count(), 0)


## Restaurar o mundo joga fora os cascos que nenhum golpe levou.
func test_restoring_the_world_drops_the_unused_hulls() -> void:
	_breakables.foresee_world_impact(_blast(), _spell)
	await _wait_for_the_forge()
	assert_gt(_hulls.ready_count(), 0)

	_breakables.restore()

	assert_eq(_hulls.ready_count(), 0)
	assert_true(_hulls.is_idle())


## Para este lado: dos outros o estouro pega dois pedaços de mesmo sorteio (WildsSeed.sub_seed
## repete a semente de alguns), com pedras iguais, e um casco só atende uma delas.
func _blast() -> Impact:
	var target: Vector3 = _spawn + Vector3(0.0, 0.0, 40.0)

	target.y = _streamer.height_at(target.x, target.z) + ExplosionSpell.BLAST_HEIGHT

	return Impact.new(target, Vector3.DOWN, ExplosionSpell.radius_for(STRONG), STRONG)


func _foreseen() -> WildsFloraSweep:
	return _breakables._foresight.foreseen_by(WildsBreakables._id_of(_spell))[0]


func _wait_for_the_forge() -> void:
	OwnThreads.wait_for(_foreseen().task)

	while not _hulls.is_idle():
		await wait_process_frames(1)


## Como cada peça solta sai, numa ordem que não depende de qual corpo em branco a vestiu.
func _flights() -> Array:
	var flights: Array = _loose_pieces().map(_flight_of).map(var_to_str)

	flights.sort()

	return flights


func _flight_of(piece: BreakablePiece) -> Array:
	return [
		piece.global_transform,
		piece.linear_velocity,
		piece.angular_velocity,
		piece.mass,
		piece.local_bounds(),
		_view(piece).mesh.get_instance_id(),
		_view(piece).scale,
		(_shape(piece) as ConvexPolygonShape3D).points,
		piece.collision_layer,
		piece.collision_mask,
	]


func _distinct_hulls(sweep: WildsFloraSweep) -> int:
	var distinct: Dictionary[PackedVector3Array, bool] = {}

	for thrown: WildsThrownPlant in sweep.hit.thrown_from.values():
		distinct[thrown.hull_points] = true

	return distinct.size()


func _loose_pieces() -> Array[Node]:
	return _breakables.get_node("Debris").get_children().filter(
		func(node: Node) -> bool: return node.is_loose
	)


## Fruta solta não é planta jogada: tem a caixa dela, feita na hora.
func _is_plant_or_shard(piece: Node) -> bool:
	return not _view(piece).mesh is SphereMesh


func _view(piece: Node) -> MeshInstance3D:
	return piece.get_child(1)


func _shape(piece: Node) -> Shape3D:
	return (piece.get_child(0) as CollisionShape3D).shape
