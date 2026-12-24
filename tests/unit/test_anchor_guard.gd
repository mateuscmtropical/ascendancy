extends GutTest
## A guarda de Anchorfoot: acorda perto do jogador, fica em pé no chão, fora das casas, e a ronda
## anda pela rua.

const STRENGTH: int = 7

var _terrain: WildsTerrain
var _listener: Node3D
var _place: Anchorfoot


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_place = add_child_autofree(Anchorfoot.new(_terrain.height_at, null, _listener))
	_place.folk.process_mode = Node.PROCESS_MODE_DISABLED


func test_the_guard_wakes_near_the_player_and_goes_when_he_leaves() -> void:
	_place.guard.look_around()
	assert_eq(_place.guard.members().size(), 0)
	await _come_near()
	assert_eq(_place.guard.members().size(), STRENGTH)
	_listener.global_position = Vector3.ZERO
	_place.guard.look_around()
	await wait_physics_frames(2)
	assert_eq(_place.guard.members().size(), 0)


func test_the_chain_groans_and_everyone_stops_to_look_and_goes_on() -> void:
	await _come_near()

	var groan: ChainGroan = _place.get_node("ChainGroan")
	var walkers: Array[BeatWalker] = groan.folk().filter(
		func(one: BeatWalker) -> bool: return not one.beat.is_empty()
	)

	assert_gt(groan.folk().size(), 4)
	assert_gt(walkers.size(), 0)
	groan.groan()
	await wait_seconds(ChainGroan.LATE + 1.6)

	for walker in walkers:
		var here: Vector3 = walker.global_position
		var toward: Vector3 = (groan.global_position - here) * Vector3(1.0, 0.0, 1.0)

		assert_true(walker.is_staring())
		assert_gt(walker.global_basis.z.dot(toward.normalized()), 0.8, "looks at the chain")

	await wait_seconds(ChainGroan.HUSH_SECONDS)

	for walker in walkers:
		assert_false(walker.is_staring())
		assert_true(walker.is_physics_processing(), "goes on with the beat")


func test_everyone_stands_on_the_ground_and_clear_of_walls() -> void:
	await _come_near()

	for soldier: PostSoldier in _place.guard.members():
		var here: Vector3 = soldier.global_position
		var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var ball: SphereShape3D = SphereShape3D.new()

		ball.radius = 0.35
		body.shape = ball
		body.transform.origin = here + Vector3.UP * 1.1
		body.exclude = [soldier.get_rid()]
		assert_almost_eq(here.y, _terrain.height_at(here.x, here.z), 0.05, soldier.name)
		assert_eq(
			_place.get_world_3d().direct_space_state.intersect_shape(body).size(), 0, soldier.name
		)


func test_the_round_walks_the_street_and_never_leaves_it() -> void:
	for aside in AnchorGuard.BEAT_ASIDE:
		for spot in AnchorGuard.beat_of(aside):
			var here: Vector3 = AnchorGround.frame().affine_inverse() * Vector3(spot.x, 0.0, spot.y)

			assert_lt(absf(here.x - AnchorGround.road_at(here.z).x), 3.2)


func _come_near() -> void:
	_listener.global_position = AnchorGround.frame() * Vector3(0.0, 0.0, 40.0)
	_place.guard.look_around()
	await wait_process_frames(STRENGTH + 5)
	await wait_physics_frames(2)
