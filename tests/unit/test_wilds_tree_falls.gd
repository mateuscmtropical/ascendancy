extends GutTest
## Nenhuma árvore derrubada fica flutuando (visto pelo dono do jogo): a solta (corpo físico) apoia o
## tronco no chão em vez da caixa da copa, e a que o vento deita (WildsTreeFalls) segue o terreno.

const KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BROADLEAF_ROUND, WildsFlora.Kind.OLD_TREE_WIDE, WildsFlora.Kind.PINE_FULL
]
const SIZE: Vector3 = Vector3(0.3, 2.5, 8.0)
const SETTLE_SECONDS: float = 6.0
const MOST_GAP: float = 0.6


func test_a_loose_tree_comes_to_rest_with_its_trunk_on_the_ground() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var gaps: Array[float] = []
	var pieces: Array[BreakablePiece] = []

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	ground.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(ground)

	for index in KINDS.size():
		pieces.append(_tipping_tree(KINDS[index], Vector3(index * 30.0, 0.5, 0.0)))

	await wait_seconds(SETTLE_SECONDS)

	for index in KINDS.size():
		var trunk: float = WildsFloraBreaker.size_of(KINDS[index], Transform3D.IDENTITY).x

		gaps.append(pieces[index].global_position.y - trunk)

	assert_lt(gaps.max(), MOST_GAP, "o pé do tronco encosta no chão: %s" % [gaps])


func test_a_felled_tree_follows_flat_ground_and_slopes() -> void:
	for slope: float in [-0.3, 0.0, 0.4]:
		var ground: Callable = func(x: float, _z: float) -> float: return x * slope
		var lying: Transform3D = WildsTreeFalls.lying(
			Transform3D.IDENTITY, Vector2.RIGHT, SIZE, ground
		)
		var tip: Vector3 = lying * (Vector3.UP * SIZE.z)
		var above: float = tip.y - ground.call(tip.x, tip.z)

		assert_gt(above, 0.0, "a ponta não entra no chão (ladeira %.1f)" % slope)
		assert_lt(above, SIZE.y * 0.75, "nem fica no ar")
		assert_gt(tip.x, SIZE.z * 0.8, "cai para longe do centro")


func test_a_fall_starts_standing_and_ends_lying() -> void:
	var falls: WildsTreeFalls = autofree(WildsTreeFalls.new())

	assert_almost_eq(falls._share_at(0.0, 1.5), 0.0, 0.001)
	assert_almost_eq(falls._share_at(1.5, 1.5), 1.0, 0.001)
	assert_almost_eq(falls._share_at(9.0, 1.5), 1.0, 0.001)
	assert_lt(falls._share_at(0.5, 1.5), 0.2, "devagar no começo")


## Com o giro guardado pelo lado comprido, árvores de certos rumos davam a volta antes de deitar.
func test_the_fall_pose_matches_turning_from_standing_to_lying_whatever_way_it_faces() -> void:
	var ways: int = 12

	for pair in ways * ways:
		@warning_ignore("integer_division")
		var fall: Vector2 = Vector2.from_angle((pair / ways) * TAU / ways)

		_check_fall_pose((pair % ways) * TAU / ways, fall)


func _check_fall_pose(yaw: float, away: Vector2) -> void:
	var standing: Transform3D = Transform3D(
		Basis.from_scale(Vector3.ONE * 1.3).rotated(Vector3.UP, yaw), Vector3(10.0, 2.0, 5.0)
	)
	var ground: Callable = func(x: float, _z: float) -> float: return x * 0.2
	var lying: Transform3D = WildsTreeFalls.lying(standing, away, SIZE, ground)
	var turn: Quaternion = WildsTreeFalls.turn_between(standing, lying)
	var fall: Dictionary = {
		"from": standing, "to": lying, "axis": turn.get_axis(), "angle": turn.get_angle()
	}

	for share: float in [0.0, 0.3, 0.7, 1.0]:
		var pose: Transform3D = WildsTreeFalls.pose_at(fall, share)
		var expected: Transform3D = standing.interpolate_with(lying, share)

		assert_true(pose.is_equal_approx(expected), "a %.1f da queda: %s" % [share, pose])


## Uma explosão na mata soltava cinco frutas com física por árvore que já tinha virado carvão.
func test_fruit_burns_with_its_tree() -> void:
	var debris: WildsFloraDebris = add_child_autofree(WildsFloraDebris.new())
	var kind: WildsFlora.Kind = WildsFlora.Kind.APPLE_TREE
	var blow: Impact = Impact.new(Vector3.ZERO, Vector3.RIGHT, 3.0, 2000.0)

	debris.drop_fruit(Transform3D.IDENTITY, kind, WildsFloraHit.new(blow, 10.0))
	assert_eq(debris.get_child_count(), 0)

	debris.drop_fruit(Transform3D.IDENTITY, kind, WildsFloraHit.new(blow, 0.0))
	assert_eq(debris.get_child_count(), WildsFloraDebris.FRUIT_COUNT)


func _tipping_tree(kind: WildsFlora.Kind, spot: Vector3) -> BreakablePiece:
	var mesh: Mesh = WildsFloraBreaker.whole(kind)
	var placed: Transform3D = Transform3D(Basis.IDENTITY, spot)
	var parent: Node3D = add_child_autofree(Node3D.new())
	var piece: BreakablePiece = WildsFloraBreaker.make_piece(
		mesh,
		placed,
		Destruction.Substance.WOOD,
		parent,
		WildsFloraBreaker.hull_of(kind, mesh, placed)
	)

	piece.break_free()
	piece.linear_velocity = Vector3(4.0, 1.0, 0.0)
	piece.angular_velocity = Vector3(0.0, 0.0, -1.6)

	return piece
