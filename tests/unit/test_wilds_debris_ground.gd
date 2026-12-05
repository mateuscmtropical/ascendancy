extends GutTest
## Chão para o entulho solto longe do jogador (features/wilds/wilds_debris_ground.gd,
## wilds_solid_chunks.gd). Antes, só o anel em volta do foco tinha colisão: os troncos que uma
## explosão longe jogava além dele caíam pelo mundo para sempre, acordados (210 de 260 pedaços dez
## segundos depois do estrondo, a física dobrando de custo).

const WORLD_SEED: int = 4242
const SETTLE_SECONDS: float = 20.0
## Pedaço (em pedaços de 64 m) fora do anel sólido do foco, dentro do alcance carregado.
const FAR_RINGS: int = 3

var _streamer: WildsStreamer
var _debris: WildsDebrisGround
var _focus: Node3D
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_focus = add_child_autoqfree(Node3D.new())
	_streamer.view_radius = FAR_RINGS
	_streamer.open_world(WORLD_SEED)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_focus.global_position = _spawn
	_streamer.focus = _focus
	_streamer.load_around(_spawn)
	_debris = WildsDebrisGround.new()
	_debris.streamer = _streamer
	_debris.ground = func(point: Vector3) -> float: return _streamer.height_at(point.x, point.z)
	add_child_autoqfree(_debris)


func after_each() -> void:
	Destruction.restore_world(get_tree())


func test_a_chunk_far_from_the_player_gets_collision_while_debris_lies_on_it() -> void:
	var far: Vector3 = _far_spot()
	var piece: BreakablePiece
	var view: WildsChunkView

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	view = _view_at(far)
	assert_false(view.is_solid(), "longe do foco o pedaço começa sem colisão")
	piece = _loose_piece_at(far + Vector3.UP * 3.0)

	_debris.refresh()
	await wait_process_frames(3)
	assert_true(view.is_solid(), "com entulho em cima, o pedaço ganha chão")

	piece.queue_free()
	await wait_process_frames(1)
	_debris.refresh()
	await wait_process_frames(3)
	assert_false(view.is_solid(), "sem entulho, volta a ficar sem colisão")


func test_a_piece_lands_on_the_far_ground_instead_of_falling_forever() -> void:
	var far: Vector3 = _far_spot()
	var piece: BreakablePiece
	var ground: float

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	ground = _streamer.height_at(far.x, far.z)
	piece = _loose_piece_at(Vector3(far.x, ground + 6.0, far.z))
	_debris.refresh()
	await wait_physics_frames(120)

	assert_gt(piece.global_position.y, ground - 1.0, "o entulho para no chão")


func test_the_chunk_ahead_of_a_flying_piece_is_made_solid_before_it_lands() -> void:
	var far: Vector3 = _far_spot()
	var piece: BreakablePiece = _loose_piece_at(far - Vector3.RIGHT * 20.0 + Vector3.UP * 30.0)
	var ahead: Vector3 = far - Vector3.RIGHT * 20.0 + Vector3.RIGHT * WildsChunk.SIZE

	piece.linear_velocity = Vector3.RIGHT * WildsChunk.SIZE / WildsDebrisGround.LOOKAHEAD_SECONDS
	_debris.refresh()

	assert_true(_streamer.solid_chunks.is_held(_coords_of(ahead)))


func test_a_piece_already_deep_under_the_ground_is_taken_away() -> void:
	var far: Vector3 = _far_spot()
	var ground: float
	var deep: BreakablePiece
	var resting: BreakablePiece

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	ground = _streamer.height_at(far.x, far.z)
	deep = _loose_piece_at(Vector3(far.x, ground - WildsDebrisGround.FALLEN_DEPTH - 2.0, far.z))
	resting = _loose_piece_at(Vector3(far.x, ground + 0.5, far.z))

	assert_true(_debris.has_fallen(deep))
	assert_false(_debris.has_fallen(resting))
	assert_false(
		_debris.has_fallen(_loose_piece_at(Vector3(1.0e7, -9999.0, 1.0e7))),
		"fora do mundo gerado não decide"
	)

	_debris.refresh()

	assert_eq(deep.collision_layer, 0, "o que caiu some")
	assert_ne(resting.collision_layer, 0)


func _far_spot() -> Vector3:
	var spot: Vector3 = _spawn + Vector3.RIGHT * WildsChunk.SIZE * (FAR_RINGS - 1)

	return Vector3(spot.x, _streamer.terrain.height_at(spot.x, spot.z), spot.z)


func _coords_of(point: Vector3) -> Vector2i:
	return WildsChunk.coords_of(point.x, point.z)


func _view_at(point: Vector3) -> WildsChunkView:
	var views: Array[WildsChunkView] = _streamer.views_in(Rect2(point.x, point.z, 0.1, 0.1))

	return views[0]


func _loose_piece_at(spot: Vector3) -> BreakablePiece:
	var piece: BreakablePiece = BreakablePiece.make_box(
		Vector3.ONE, Destruction.Substance.WOOD, StandardMaterial3D.new()
	)

	add_child_autoqfree(piece)
	piece.global_position = spot
	piece.break_free()

	return piece


## Duas peças seguidas no fundo: a segunda era pulada (fade_out tira da lista no meio do laço).
func test_two_pieces_deep_in_a_row_are_both_taken_away() -> void:
	var far: Vector3 = _far_spot()
	var ground: float
	var deep: Vector3
	var first: BreakablePiece
	var second: BreakablePiece

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	ground = _streamer.height_at(far.x, far.z)
	deep = Vector3(far.x, ground - WildsDebrisGround.FALLEN_DEPTH - 2.0, far.z)
	first = _loose_piece_at(deep)
	second = _loose_piece_at(deep + Vector3.RIGHT)

	_debris.refresh()

	assert_eq(first.collision_layer, 0)
	assert_eq(second.collision_layer, 0)
