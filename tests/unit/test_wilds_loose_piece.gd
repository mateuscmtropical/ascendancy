extends GutTest
## Peça solta que serve de novo (WildsLoosePiece, WildsFloraDebris): a explosão cheia solta ~900
## peças e só Destruction.MAX_LOOSE_PIECES ficam; as outras sumiam e eram apagadas no pior segundo
## (três nós, um corpo e uma malha cada). Agora a que some volta em branco para o estoque, e
## vestida de novo voa igual a uma recém-feita.

## Árvore sem fruta: cada golpe solta uma peça só.
const TREE: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const HIT_ENERGY: float = 900.0
const FLIGHT_TICKS: int = 40

var _debris: WildsFloraDebris
var _placed: Transform3D


func before_each() -> void:
	_placed = Transform3D(
		Basis.from_euler(Vector3(0.0, 0.7, 0.0)).scaled(Vector3.ONE * 1.3),
		Vector3(4.0, 200.0, -3.0)
	)
	WildsFloraBreaker.prepare(TREE)
	_debris = add_child_autofree(WildsFloraDebris.new())


func after_each() -> void:
	Destruction.restore_world(get_tree())


func test_a_piece_that_fades_goes_back_to_the_stock_and_no_node_is_freed() -> void:
	var piece: BreakablePiece = _throw_tree(_burning_hit())
	var view: MeshInstance3D = piece.get_child(1)
	var nodes_before: int = _debris.get_child_count()

	await _fly(5)
	assert_gt(piece.get_child_count(), 2, "a árvore voa em chamas")

	await _fade(piece)

	assert_true(is_instance_valid(piece), "a peça não foi apagada")
	assert_eq(_debris.get_child_count(), nodes_before)
	assert_eq(_debris.blank_count(), 1, "voltou para o estoque")
	assert_does_not_have(Destruction.loose_pieces(), piece)
	assert_false(piece.is_loose)
	assert_true(piece.freeze, "parada")
	assert_eq(piece.collision_layer, 0, "nada a acerta")
	assert_null(view.mesh, "nada a vê")
	assert_null(view.material_overlay, "sem a fuligem da vida de antes")
	assert_eq(_lasting_children(piece), 2)
	assert_eq(_debris._tree_fires, 0, "o fogo preso nela acabou com ela")


## A mesma árvore, o mesmo golpe: a peça que já voou em chamas, bateu e sumiu sai e voa como a nova.
func test_a_piece_thrown_again_flies_like_a_new_one() -> void:
	var first: BreakablePiece = _throw_tree(_burning_hit())
	var new_flight: Array = []
	var again: BreakablePiece

	first.linear_velocity = Vector3(31.0, -7.0, 5.0)
	first.angular_velocity = Vector3(3.0, 9.0, -4.0)
	first._on_body_entered(self)
	await _fly(5)
	await _fade(first)

	again = _throw_tree(_plain_hit())
	assert_same(again, first, "a mesma peça, vestida de novo")
	first = _throw_tree(_plain_hit())
	assert_ne(first, again, "e uma feita na hora")

	assert_eq(_look_of(again), _look_of(first))

	# Uma de cada vez no mesmo lugar: juntas bateriam uma na outra.
	Destruction.restore_world(get_tree())
	await wait_physics_frames(2)
	first = _throw_tree(_plain_hit())
	new_flight = await _flight_of(first)
	await _fade(first)
	again = _throw_tree(_plain_hit())

	assert_same(again, first)
	assert_eq(await _flight_of(again), new_flight, "o mesmo voo, tique a tique")


## O tempo da vida de antes não pode acabar com a de agora.
func test_a_piece_thrown_again_is_counted_once_and_gets_its_whole_time() -> void:
	var piece: BreakablePiece = _throw_tree(_plain_hit())
	var again: BreakablePiece

	# Como a que cai pelo chão (WildsDebrisGround): some ainda na lista dos soltos.
	Destruction.fade_out(piece)
	await _fade(piece)
	again = _throw_tree(_plain_hit())
	Destruction._expire(get_tree())

	assert_same(again, piece)
	assert_eq(Destruction.loose_pieces().count(again), 1)
	assert_false(again.is_fading)
	assert_eq(again.collision_layer, BreakablePiece.LOOSE_LAYERS)


## A que queimou inteira e volta ao fogo pega a fuligem de agora, não a da vida de antes.
func test_a_burnt_piece_thrown_into_fire_again_gets_its_soot_anew() -> void:
	var piece: BreakablePiece = _throw_tree(_burning_hit())
	var view: MeshInstance3D = piece.get_child(1)
	var again: BreakablePiece

	assert_eq(piece._scorch, 1.0, "só a casca preta voa")
	await _fade(piece)
	again = _debris.throw(WildsFloraBreaker.whole(TREE), _placed, TREE, _burning_hit())

	assert_same(again, piece)
	assert_eq(again._scorch, WildsFloraDebris.THROWN_SCORCH)
	assert_true(SootyMaterials.is_sooty(view.get_surface_override_material(0)))
	assert_eq(view.get_instance_shader_parameter(&"scorch"), WildsFloraDebris.THROWN_SCORCH)


## A fruta só é solta, sem empurrão: a peça que volta do estoque não pode ficar dormindo no ar.
func test_a_piece_from_the_stock_set_loose_without_a_push_falls() -> void:
	var piece: BreakablePiece = _throw_tree(_plain_hit())
	var height: float

	await _fade(piece)
	piece = _debris._make_piece(WildsFloraBreaker.whole(TREE), _placed, Destruction.Substance.WOOD)
	piece.break_free()
	height = piece.global_position.y
	await _fly(20)

	assert_lt(piece.global_position.y, height - 0.3)


## Passou do limite de soltos, os mais velhos somem como antes, mas voltam para o estoque.
func test_the_pieces_past_the_cap_fade_into_the_stock() -> void:
	var extra: int = 3
	var hit: WildsFloraHit = _plain_hit()

	for index in Destruction.MAX_LOOSE_PIECES + extra:
		_placed.origin.x += 40.0
		_throw_tree(hit)

	assert_eq(Destruction.loose_piece_count(), Destruction.MAX_LOOSE_PIECES)
	assert_eq(_debris.blank_count(), 0, "as que somem ainda estão à vista, encolhendo")

	await wait_seconds(BreakablePiece.FADE_SECONDS + 0.2)

	assert_eq(_debris.blank_count(), extra)
	assert_eq(_debris.get_child_count(), Destruction.MAX_LOOSE_PIECES + extra)
	assert_eq(Destruction.loose_piece_count(), Destruction.MAX_LOOSE_PIECES)


## Restaurar o mundo no meio do sumiço apaga tudo: a peça que ia sumir não volta ao estoque.
func test_a_piece_cleared_while_it_fades_never_enters_the_stock() -> void:
	var piece: WildsLoosePiece = _throw_tree(_plain_hit())

	Destruction.fade_out(piece)
	_debris.clear()
	piece.leave()

	assert_eq(_debris.blank_count(), 0)
	await wait_process_frames(2)
	assert_false(is_instance_valid(piece))


## Joga a árvore e devolve a peça dela (a mais nova dos soltos, nova ou vinda do estoque).
func _throw_tree(hit: WildsFloraHit) -> BreakablePiece:
	_debris.throw_plant(WildsThrownPlant.new(TREE, _placed, hit), hit)

	return Destruction.loose_pieces()[-1]


func _plain_hit() -> WildsFloraHit:
	return WildsFloraHit.new(
		Impact.new(_placed.origin + Vector3(-2.0, 1.0, 0.5), Vector3.RIGHT, 4.0, HIT_ENERGY), 0.0
	)


func _burning_hit() -> WildsFloraHit:
	var hit: WildsFloraHit = _plain_hit()

	hit.fire_reach = 30.0

	return hit


func _fly(ticks: int) -> void:
	await wait_physics_frames(ticks)


## Some com a peça e espera ela acabar de sumir.
func _fade(piece: BreakablePiece) -> void:
	Destruction.fade_out(piece)
	await wait_seconds(BreakablePiece.FADE_SECONDS + 0.2)


## Onde a peça está e como anda em cada tique de um voo livre.
func _flight_of(piece: BreakablePiece) -> Array:
	var flight: Array = []

	for tick in FLIGHT_TICKS:
		await get_tree().physics_frame
		flight.append([piece.global_transform, piece.linear_velocity, piece.angular_velocity])

	return flight


## Tudo o que se vê e o que a física usa de uma peça recém-solta.
func _look_of(piece: BreakablePiece) -> Array:
	return (
		_state_of(piece)
		+ [
			piece.global_transform,
			piece.mass,
			piece.local_bounds(),
			piece.substance,
			(piece.get_child(0) as CollisionShape3D).shape.points,
		]
		+ _own_values_of(piece)
	)


## Todas as variáveis do script da peça: nada da vida de antes pode sobrar em nenhuma.
func _own_values_of(piece: BreakablePiece) -> Array:
	var own: Array = piece.get_property_list().filter(
		func(property: Dictionary) -> bool: return property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE
	)

	return own.map(func(property: Dictionary) -> Variant: return piece.get(property.name))


## O estado de uma peça, fora o lugar e a forma.
func _state_of(piece: BreakablePiece) -> Array:
	var collision: CollisionShape3D = piece.get_child(0)
	var view: MeshInstance3D = piece.get_child(1)

	return [
		piece.is_loose,
		piece.is_fading,
		piece.freeze,
		piece.freeze_mode,
		piece.collision_layer,
		piece.collision_mask,
		piece.contact_monitor,
		piece.max_contacts_reported,
		piece.linear_velocity,
		piece.angular_velocity,
		piece._knocks_left,
		piece._scorch,
		piece.body_entered.get_connections().size(),
		_lasting_children(piece),
		collision.shape == null,
		view.mesh,
		view.scale,
		view.transform,
		view.material_overlay,
		view.visible,
	]


## Quantos filhos ficam: o fogo preso na peça que sumiu sai no fim do quadro.
func _lasting_children(piece: BreakablePiece) -> int:
	var lasting: Array[Node] = piece.get_children().filter(
		func(node: Node) -> bool: return not node.is_queued_for_deletion()
	)

	return lasting.size()


## A fruta sai do estoque só com break_free: herdava o voo da peça anterior.
func test_a_piece_from_the_stock_keeps_nothing_of_its_last_flight() -> void:
	var piece: BreakablePiece = _throw_tree(_plain_hit())

	piece.linear_velocity = Vector3(30.0, 20.0, 0.0)
	piece.angular_velocity = Vector3(0.0, 15.0, 0.0)
	await _fade(piece)
	piece = _debris._make_piece(WildsFloraBreaker.whole(TREE), _placed, Destruction.Substance.WOOD)

	assert_eq(piece.linear_velocity, Vector3.ZERO)
	assert_eq(piece.angular_velocity, Vector3.ZERO)
