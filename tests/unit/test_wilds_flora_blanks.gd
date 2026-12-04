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

	debris.shatter(placed, kind, hit)

	for piece: BreakablePiece in debris.get_children():
		var bounds: AABB = piece.local_bounds()

		hulls[_shape(piece)] = true
		assert_eq(_shape(piece).points, WildsFloraBreaker._box_hull(bounds).points)

	assert_eq(debris.get_child_count(), 8)
	assert_eq(hulls.size(), 1)


func _view(piece: BreakablePiece) -> MeshInstance3D:
	return piece.find_children("*", "MeshInstance3D", false, false)[0]


func _shape(piece: BreakablePiece) -> ConvexPolygonShape3D:
	return piece.find_children("*", "CollisionShape3D", false, false)[0].shape


## Pé (mundo) de uma planta do tipo sort ainda em pé num pedaço carregado.
func _foot_of(sort: WildsFloraBreaker.Sort) -> Vector3:
	for view in _streamer.views_in(Rect2(_spawn.x, _spawn.z, 0.0, 0.0).grow(WildsChunk.SIZE)):
		var foot: Vector3 = _first_foot(view.content(), sort)

		if foot.is_finite():
			return foot

	return Vector3.INF


func _first_foot(content: WildsChunkContent, sort: WildsFloraBreaker.Sort) -> Vector3:
	for key: int in content.chunk().flora:
		var placed: Transform3D = content.base_transform(key, 0)
		var is_sort: bool = WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) == sort

		if is_sort and placed.basis != WildsChunkContent.NOTHING.basis:
			return content.chunk().origin() + placed.origin

	return Vector3.INF
